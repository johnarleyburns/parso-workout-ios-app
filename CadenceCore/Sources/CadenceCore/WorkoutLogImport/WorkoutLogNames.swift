import Foundation

/// Finds Cladiron's exercise for a name used by Strong, Hevy, FitNotes or Fitbod,
/// such as "Bench Press (Barbell)" or "Flat Barbell Bench Press".
public enum WorkoutLogNames {
    public static func template(for name: String) -> ExerciseTemplate? {
        let words = words(name)
        if let known = known[words], let template = ExerciseLibrary.template(matching: known) { return template }
        // "Shrug (Barbell)" is "Barbell Shrug": the same words in another order.
        return byWords[words]
    }

    /// The equipment in brackets, for an exercise Cladiron does not have.
    static func equipment(in name: String) -> Equipment? {
        let words = words(name)
        let named: [(String, Equipment)] = [("smith", .smith), ("barbell", .barbell), ("dumbbell", .dumbbell), ("cable", .cable),
                                            ("kettlebell", .kettlebell), ("machine", .machine), ("band", .band), ("bodyweight", .bodyweight)]
        return named.first { words.contains($0.0) }?.1
    }

    static func cardioType(_ name: String) -> CardioType? {
        let words = words(name)
        let types: [(Set<String>, CardioType)] = [
            (["running", "run", "jogging", "treadmill"], .run), (["walking", "hiking", "walk"], .walk),
            (["cycling", "bike", "bicycling", "spinning", "biking"], .cycle), (["swimming", "swim"], .swim),
            (["rowing", "rower"], .rowing), (["elliptical"], .elliptical),
            (["stair", "stairmaster", "stairs"], .stairClimber), (["boxing"], .boxing), (["hiit"], .hiit),
            (["dancing", "dance", "zumba"], .dance), (["skipping", "aerobic", "aerobics", "cardio", "skiing", "climbing"], .other)]
        return types.first { !$0.0.isDisjoint(with: words) }?.1
    }

    private static let byWords: [Set<String>: ExerciseTemplate] =
        Dictionary(ExerciseLibrary.starter.map { (words($0.name), $0) }, uniquingKeysWith: { first, _ in first })

    private static let spelling = ["db": "dumbbell", "bb": "barbell", "kb": "kettlebell", "flye": "fly", "flies": "fly", "flyes": "fly",
                                   "tricep": "triceps", "bicep": "biceps", "delts": "delt", "abs": "ab", "pulldowns": "pulldown"]
    private static let joined = ["pull up": "pullup", "push up": "pushup", "chin up": "chinup", "sit up": "situp", "step up": "stepup",
                                 "skull crusher": "skullcrusher", "pull down": "pulldown", "push down": "pushdown", "t bar": "tbar",
                                 "ez bar": "ezbar", "v bar": "vbar", "body weight": "bodyweight", "stiff legged": "stiff leg",
                                 "single leg": "one leg", "single arm": "one arm", "flat bench": "bench"]
    private static let ignored: Set<String> = ["the", "a", "with", "on", "grip", "medium", "using", "and"]

    static func words(_ name: String) -> Set<String> {
        let lower = name.lowercased().replacingOccurrences(of: "'", with: "")
        var text = String(String.UnicodeScalarView(lower.unicodeScalars.map {
            CharacterSet.alphanumerics.contains($0) ? $0 : " "
        })).split(separator: " ").map { word -> String in
            let word = String(word)
            if let known = spelling[word] { return known }
            // "curls" is "curl", but "press" stays "press".
            guard word.count > 3, word.hasSuffix("s"), !word.hasSuffix("ss"), !["triceps", "biceps"].contains(word) else { return word }
            return String(word.dropLast())
        }.joined(separator: " ")
        for (long, short) in joined { text = " \(text) ".replacingOccurrences(of: " \(long) ", with: " \(short) ").trimmingCharacters(in: .whitespaces) }
        return Set(text.split(separator: " ").map(String.init)).subtracting(ignored)
    }

    /// The common lifts whose names differ by more than word order.
    static let names: [String: [String]] = [
        "Bench Press": ["Bench Press (Barbell)", "Flat Barbell Bench Press"],
        "Incline Bench Press": ["Incline Bench Press (Barbell)", "Incline Barbell Bench Press"],
        "Decline Barbell Bench Press": ["Decline Bench Press (Barbell)", "Decline Bench Press"],
        "Dumbbell Bench Press": ["Bench Press (Dumbbell)", "Flat Dumbbell Bench Press"],
        "Decline Dumbbell Bench Press": ["Decline Bench Press (Dumbbell)"],
        "Smith Machine Bench Press": ["Bench Press (Smith Machine)"],
        "Smith Machine Incline Bench Press": ["Incline Bench Press (Smith Machine)"],
        "Close-Grip Bench Press": ["Bench Press - Close Grip (Barbell)", "Close Grip Barbell Bench Press"],
        "Machine Chest Press": ["Chest Press (Machine)", "Seated Machine Chest Press", "Iso-Lateral Chest Press (Machine)", "Machine Bench Press"],
        "Dumbbell Fly": ["Chest Fly (Dumbbell)", "Flat Dumbbell Fly"],
        "Incline Dumbbell Fly": ["Incline Chest Fly (Dumbbell)"],
        "Pec Deck": ["Chest Fly", "Butterfly (Pec Deck)", "Chest Fly (Machine)", "Seated Machine Fly", "Machine Fly", "Butterfly"],
        "Cable Fly": ["Cable Fly Crossovers", "Chest Fly (Band)", "Chest Fly (Cable)"],
        "Push-Up": ["Push Up", "Pushups", "Push Up (Bodyweight)"],
        "Dip": ["Chest Dip", "Parallel Bar Triceps Dip", "Triceps Dip", "Dips", "Chest Dip (Weighted)", "Triceps Dip (Weighted)"],
        "Assisted Dip": ["Chest Dip (Assisted)", "Triceps Dip (Assisted)", "Assisted Dip"],
        "Deadlift": ["Deadlift (Barbell)", "Barbell Deadlift"],
        "Sumo Deadlift": ["Sumo Deadlift (Barbell)", "Barbell Sumo Deadlift"],
        "Trap Bar Deadlift": ["Deadlift (Trap bar)", "Hex Bar Deadlift"],
        "Romanian Deadlift": ["Romanian Deadlift (Barbell)", "RDL"],
        "Stiff-Leg Deadlift": ["Stiff Leg Deadlift (Barbell)", "Straight Leg Deadlift", "Straight Leg Deadlift (Barbell)"],
        "Stiff-Legged Dumbbell Deadlift": ["Stiff Leg Deadlift (Dumbbell)", "Romanian Deadlift (Dumbbell)", "Dumbbell Romanian Deadlift"],
        "Barbell Row": ["Bent Over Row (Barbell)", "Bent Over Barbell Row", "Pendlay Row (Barbell)", "Pendlay Row"],
        "Bent Over Two-Dumbbell Row": ["Bent Over Row (Dumbbell)", "Dumbbell Bent Over Row"],
        "One-Arm Dumbbell Row": ["Dumbbell Row", "Bent Over One Arm Row (Dumbbell)", "Single Arm Dumbbell Row"],
        "T-Bar Row": ["T Bar Row"],
        "Seated Cable Row": ["Seated Row (Cable)", "Seated Cable Row - V Grip (Cable)", "Seated Cable Row - Bar Grip", "Cable Row", "Seated Cable Row (V Bar)"],
        "Machine Seated Row": ["Seated Row (Machine)", "Seated Row Machine", "Iso-Lateral Row (Machine)", "Machine Row"],
        "Lat Pulldown": ["Lat Pulldown (Cable)"],
        "Machine Lat Pulldown": ["Lat Pulldown (Machine)"],
        "Close-Grip Lat Pulldown": ["Lat Pulldown - Close Grip (Cable)", "Lat Pulldown - Underhand (Cable)", "Reverse Grip Lat Pulldown (Cable)"],
        "Wide-Grip Lat Pulldown": ["Lat Pulldown - Wide Grip (Cable)"],
        "One Arm Lat Pulldown": ["Lat Pulldown (Single Arm)", "Lat Pulldown - Single Arm (Cable)"],
        "Straight-Arm Pulldown": ["Straight Arm Lat Pulldown (Cable)", "Straight Arm Cable Pushdown", "Lat Pushdown"],
        "Pull-Up": ["Pull Up", "Pull Up (Weighted)", "Weighted Pull Up", "Pullups", "Pull Up (Bodyweight)"],
        "Band Assisted Pull-Up": ["Pull Up (Band)"],
        "Assisted Chin-Up": ["Pull Up (Assisted)", "Chin Up (Assisted)", "Assisted Pull Up", "Assisted Machine Pull Up"],
        "Chin-Up": ["Chin Up", "Chin Up (Weighted)", "Weighted Chin Up"],
        "Back Extension": ["Back Extension (Hyperextension)", "Back Extension (Weighted Hyperextension)", "Hyperextension"],
        "Machine Back Extension": ["Back Extension (Machine)"],
        "Overhead Press": ["Overhead Press (Barbell)", "Standing Military Press (Barbell)", "Shoulder Press (Barbell)", "Strict Military Press (Barbell)", "OHP", "Military Press"],
        "Seated Barbell Military Press": ["Seated Overhead Press (Barbell)", "Seated Shoulder Press (Barbell)", "Seated Barbell Shoulder Press"],
        "Seated Dumbbell Shoulder Press": ["Shoulder Press (Dumbbell)", "Seated Overhead Press (Dumbbell)", "Overhead Press (Dumbbell)", "Dumbbell Shoulder Press"],
        "Machine Shoulder Press": ["Shoulder Press (Machine)", "Seated Shoulder Press (Machine)", "Shoulder Press (Plate Loaded)", "Shoulder Press (Machine Plates)"],
        "Smith Machine Overhead Shoulder Press": ["Overhead Press (Smith Machine)", "Shoulder Press (Smith Machine)"],
        "Arnold Press": ["Arnold Press (Dumbbell)"],
        "Dumbbell Lateral Raise": ["Lateral Raise (Dumbbell)", "Lateral Raise", "Side Raise", "Lateral Dumbbell Raise"],
        "Cable Lateral Raise": ["Lateral Raise (Cable)", "Single Arm Lateral Raise (Cable)"],
        "Machine Lateral Raise": ["Lateral Raise (Machine)"],
        "Front Dumbbell Raise": ["Front Raise (Dumbbell)", "Front Raise"],
        "Front Cable Raise": ["Front Raise (Cable)"],
        "Front Plate Raise": ["Front Raise (Plate)"],
        "Rear Delt Fly": ["Reverse Fly (Dumbbell)", "Rear Delt Reverse Fly (Dumbbell)", "Rear Delt Dumbbell Raise", "Dumbbell Rear Delt Raise"],
        "Cable Rear Delt Fly": ["Reverse Fly (Cable)", "Rear Delt Reverse Fly (Cable)"],
        "Machine Reverse Fly": ["Reverse Fly (Machine)", "Rear Delt Reverse Fly (Machine)", "Rear Delt Machine Fly"],
        "Face Pull": ["Face Pull (Cable)", "Cable Face Pull"],
        "Barbell Curl": ["Bicep Curl (Barbell)", "Barbell Curl"],
        "Dumbbell Curl": ["Bicep Curl (Dumbbell)", "Dumbbell Bicep Curl"],
        "Cable Curl": ["Bicep Curl (Cable)", "Cable Bicep Curl"],
        "Machine Bicep Curl": ["Bicep Curl (Machine)"],
        "EZ-Bar Curl": ["EZ Bar Biceps Curl", "Bicep Curl (EZ Bar)", "EZ-Bar Curl"],
        "Hammer Curl": ["Hammer Curl (Dumbbell)", "Dumbbell Hammer Curl"],
        "Cable Hammer Curl": ["Hammer Curl (Cable)", "Rope Cable Curl"],
        "Incline Dumbbell Curl": ["Incline Curl (Dumbbell)", "Seated Incline Curl (Dumbbell)", "Seated Incline Dumbbell Curl"],
        "Preacher Curl": ["Preacher Curl (Machine)", "Preacher Curl (Barbell)", "Preacher Curl (EZ Bar)", "EZ-Bar Preacher Curl"],
        "One Arm Dumbbell Preacher Curl": ["Preacher Curl (Dumbbell)", "Dumbbell Preacher Curl"],
        "Concentration Curl": ["Concentration Curl (Dumbbell)", "Dumbbell Concentration Curl"],
        "Reverse Curl": ["Reverse Curl (Barbell)"],
        "Wrist Curl": ["Seated Palms Up Wrist Curl", "Wrist Curl (Dumbbell)"],
        "Triceps Pushdown": ["Triceps Pushdown (Cable - Straight Bar)", "Triceps Rope Pushdown", "Triceps Pushdown (Cable)", "Rope Push Down", "Cable Rope Tricep Extension"],
        "Skull Crusher": ["Skullcrusher (Barbell)", "Lying Triceps Extension (Barbell)", "Skull Crusher", "EZ-Bar Skullcrusher"],
        "Lying Dumbbell Tricep Extension": ["Skullcrusher (Dumbbell)", "Dumbbell Skullcrusher"],
        "Standing Dumbbell Triceps Extension": ["Triceps Extension (Dumbbell)", "Overhead Triceps Extension (Dumbbell)", "Dumbbell Overhead Triceps Extension"],
        "Cable Rope Overhead Triceps Extension": ["Triceps Extension (Cable)", "Overhead Triceps Extension (Cable)"],
        "Machine Triceps Extension": ["Triceps Extension (Machine)"],
        "Tricep Dumbbell Kickback": ["Triceps Kickback (Dumbbell)", "Dumbbell Tricep Kickback"],
        "Bench Dip": ["Bench Dip", "Triceps Bench Dip"],
        "Back Squat": ["Squat (Barbell)", "Barbell Squat", "Squat", "Back Squat (Barbell)"],
        "Front Squat": ["Front Squat (Barbell)", "Barbell Front Squat"],
        "Smith Machine Squat": ["Squat (Smith Machine)"],
        "Air Squat": ["Squat (Bodyweight)", "Bodyweight Squat"],
        "Goblet Squat": ["Goblet Squat (Dumbbell)", "Goblet Squat (Kettlebell)", "Dumbbell Goblet Squat"],
        "Dumbbell Squat": ["Squat (Dumbbell)"],
        "Hack Squat": ["Hack Squat (Machine)"],
        "Box Squat": ["Box Squat (Barbell)"],
        "Leg Press": ["Leg Press (Machine)", "Seated Leg Press (Machine)", "Leg Press Horizontal (Machine)", "Machine Leg Press"],
        "Bulgarian Split Squat": ["Bulgarian Split Squat (Dumbbell)", "Dumbbell Bulgarian Split Squat"],
        "Dumbbell Lunges": ["Lunge (Dumbbell)", "Dumbbell Lunge"],
        "Barbell Lunge": ["Lunge (Barbell)"],
        "Walking Lunge": ["Walking Lunge (Dumbbell)", "Dumbbell Walking Lunge"],
        "Dumbbell Rear Lunge": ["Reverse Lunge (Dumbbell)"],
        "Leg Extension": ["Leg Extension (Machine)", "Leg Extension Machine"],
        "Lying Leg Curl": ["Lying Leg Curl (Machine)", "Lying Leg Curl Machine", "Leg Curl", "Lying Hamstrings Curl"],
        "Seated Leg Curl": ["Seated Leg Curl (Machine)", "Seated Leg Curl Machine", "Leg Curl (Machine)"],
        "Standing Leg Curl": ["Standing Leg Curl (Machine)", "Standing Leg Curls"],
        "Standing Calf Raise": ["Standing Calf Raise (Machine)", "Standing Calf Raise Machine", "Calf Raise", "Calf Extension (Machine)"],
        "Standing Dumbbell Calf Raise": ["Standing Calf Raise (Dumbbell)"],
        "Standing Barbell Calf Raise": ["Standing Calf Raise (Barbell)"],
        "Seated Calf Raise": ["Seated Calf Raise (Machine)", "Seated Calf Raise (Plate Loaded)", "Seated Calf Raise Machine"],
        "Calf Press On The Leg Press Machine": ["Calf Press on Leg Press", "Calf Press (Machine)", "Calf Press on Seated Leg Press"],
        "Hip Thrust": ["Hip Thrust (Barbell)", "Barbell Hip Thrust"],
        "Machine Hip Thrust": ["Hip Thrust (Machine)"],
        "Barbell Glute Bridge": ["Glute Bridge (Barbell)"],
        "Glute Bridge": ["Glute Bridge", "Glute Bridge (Bodyweight)"],
        "Hip Abduction Machine": ["Hip Abductor (Machine)", "Hip Abduction (Machine)"],
        "Hip Adduction Machine": ["Hip Adductor (Machine)", "Hip Adduction (Machine)"],
        "Good Morning": ["Good Morning (Barbell)", "Barbell Good Morning"],
        "Step-Up": ["Step Up", "Dumbbell Step Up", "Step Up (Dumbbell)"],
        "Cable Crunch": ["Crunch (Cable)", "Cable Crunch", "Kneeling Cable Crunch"],
        "Machine Crunch": ["Crunch (Machine)", "Ab Crunch Machine"],
        "Crunches": ["Crunch", "Crunch (Bodyweight)"],
        "Hanging Leg Raise": ["Hanging Leg Raise", "Hanging Knee Raise"],
        "Knee/Hip Raise On Parallel Bars": ["Knee Raise (Captain's Chair)", "Knee Raise Parallel Bars", "Leg Raise Parallel Bars"],
        "Flat Bench Lying Leg Raise": ["Lying Leg Raise", "Leg Raise"],
        "Ab Wheel Rollout": ["Ab Wheel", "Ab Wheel Rollout"],
        "Russian Twist": ["Russian Twist (Bodyweight)", "Russian Twist (Weighted)"],
        "Clean and Jerk": ["Clean and Jerk (Barbell)"], "Power Clean": ["Power Clean (Barbell)"],
        "Snatch": ["Snatch (Barbell)"], "Hang Clean": ["Hang Clean (Barbell)"], "Clean and Press": ["Clean and Press (Barbell)"],
        "Thruster": ["Thruster (Barbell)"], "Push Press": ["Push Press (Barbell)"],
        "Upright Barbell Row": ["Upright Row (Barbell)", "Barbell Upright Row"],
        "Upright Cable Row": ["Upright Row (Cable)"], "Standing Dumbbell Upright Row": ["Upright Row (Dumbbell)"],
        "Farmer's Carry": ["Farmers Walk", "Farmer's Walk"],
    ]
    private static let known: [Set<String>: String] = {
        var result: [Set<String>: String] = [:]
        // A name that is already ours always means our exercise.
        for (ours, theirs) in names { for name in theirs { result[words(name)] = ours } }
        for ours in names.keys { result[words(ours)] = ours }
        return result
    }()
}
