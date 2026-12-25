import CadenceCore
import CoreBluetooth
import Foundation
import Observation

/// Cadence and power sensors over Bluetooth. Nothing connects until someone
/// picks a sensor; after that it joins every outdoor ride by itself.
@Observable
final class BikeSensorMonitor: NSObject, @unchecked Sendable {
    struct Sensor: Codable, Equatable, Identifiable {
        let id: UUID
        var name: String
    }

    static let shared = BikeSensorMonitor()
    private static let key = "bikeSensors.remembered"
    private static var cadenceService: CBUUID { CBUUID(string: "1816") }
    private static var powerService: CBUUID { CBUUID(string: "1818") }
    private static var cadenceMeasurement: CBUUID { CBUUID(string: "2A5B") }
    private static var powerMeasurement: CBUUID { CBUUID(string: "2A63") }

    private(set) var remembered: [Sensor]
    private(set) var found: [Sensor] = []
    private(set) var connected: Set<UUID> = []
    private(set) var isScanning = false
    /// Off or not allowed, in which case a scan finds nothing.
    private(set) var isUnavailable = false
    private var reading = BikeSensorDecoder.Reading()
    private var readAt: Date?

    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var peripherals: [UUID: CBPeripheral] = [:]
    @ObservationIgnored private var decoders: [UUID: BikeSensorDecoder] = [:]
    @ObservationIgnored private var wantsConnection = false

    private override init() {
        remembered = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode([Sensor].self, from: $0) } ?? []
        super.init()
    }

    /// The latest numbers, or nil once the sensor has been silent for a while.
    var current: BikeSensorDecoder.Reading? {
        guard let readAt, Date().timeIntervalSince(readAt) < 5 else { return nil }
        return reading
    }

    // MARK: Control

    /// Connects the chosen sensors for a ride.
    func beginRide() {
        guard !remembered.isEmpty else { return }
        wantsConnection = true
        withCentral()
    }

    func endRide() {
        wantsConnection = false
        for peripheral in peripherals.values { central?.cancelPeripheralConnection(peripheral) }
        (reading, readAt) = (.init(), nil)
    }

    func startScanning() {
        isScanning = true
        found = []
        withCentral()
    }

    func stopScanning() {
        isScanning = false
        central?.stopScan()
    }

    func add(_ sensor: Sensor) {
        if !remembered.contains(where: { $0.id == sensor.id }) { remembered.append(sensor) }
        save()
        wantsConnection = true
        connectRemembered()
    }

    func forget(_ id: UUID) {
        remembered.removeAll { $0.id == id }
        save()
        if let peripheral = peripherals[id] { central?.cancelPeripheralConnection(peripheral) }
    }

    private func save() { UserDefaults.standard.set(try? JSONEncoder().encode(remembered), forKey: Self.key) }

    /// Made on first use, so Bluetooth is never asked about without a reason.
    private func withCentral() {
        if central == nil { central = CBCentralManager(delegate: self, queue: .main) } else { proceed() }
    }

    private func proceed() {
        guard let central, central.state == .poweredOn else { return }
        if isScanning { central.scanForPeripherals(withServices: [Self.cadenceService, Self.powerService]) }
        if wantsConnection { connectRemembered() }
    }

    private func connectRemembered() {
        guard let central, central.state == .poweredOn else { return }
        for peripheral in central.retrievePeripherals(withIdentifiers: remembered.map(\.id)) where peripheral.state == .disconnected {
            peripherals[peripheral.identifier] = peripheral
            peripheral.delegate = self
            // Waits as long as it takes, for example until the crank turns.
            central.connect(peripheral)
        }
    }
}

extension BikeSensorMonitor: CBCentralManagerDelegate, CBPeripheralDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        isUnavailable = [.poweredOff, .unauthorized, .unsupported].contains(central.state)
        if central.state != .poweredOn { connected = [] }
        proceed()
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let id = peripheral.identifier
        guard !found.contains(where: { $0.id == id }) else { return }
        peripherals[id] = peripheral
        found.append(Sensor(id: id, name: peripheral.name ?? advertisementData[CBAdvertisementDataLocalNameKey] as? String
                            ?? String(localized: "Bike sensor")))
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        connected.insert(peripheral.identifier)
        peripheral.discoverServices([Self.cadenceService, Self.powerService])
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        connected.remove(peripheral.identifier)
        decoders[peripheral.identifier] = nil
        if wantsConnection { connectRemembered() }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for service in peripheral.services ?? [] {
            peripheral.discoverCharacteristics([Self.cadenceMeasurement, Self.powerMeasurement], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for characteristic in service.characteristics ?? [] { peripheral.setNotifyValue(true, for: characteristic) }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        var decoder = decoders[peripheral.identifier] ?? BikeSensorDecoder()
        let new = characteristic.uuid == Self.powerMeasurement ? decoder.power(data) : decoder.speedAndCadence(data)
        decoders[peripheral.identifier] = decoder
        if let cadence = new.cadence { reading.cadence = cadence }
        if let power = new.power { reading.power = power }
        readAt = Date()
    }
}
