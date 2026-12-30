#!/usr/bin/env ruby
# frozen_string_literal: true

# Inspect or update the Cladiron App Store listing through the App Store
# Connect API. Intended to run from the App Store Listing workflow, which
# supplies the API key through secrets.
#
# Usage:
#   scripts/app_store_listing.rb inspect
#   scripts/app_store_listing.rb audit
#   scripts/app_store_listing.rb apply --screenshots DIR [--locale en-US] [--version 1.1]
#   scripts/app_store_listing.rb rename-version --version 1.0 --to-version 1.1
#   scripts/app_store_listing.rb submission-metadata --metadata docs/app-store/metadata.md \
#     --iap-note docs/app-store/iap-review-note.txt \
#     --iap-screenshot docs/app-store/iap-review-screenshot.jpg \
#     --content-rights USES_THIRD_PARTY_CONTENT
#   scripts/app_store_listing.rb update-iap-price --price 29.99 --territory USA --confirm UPDATE
#   scripts/app_store_listing.rb sync-version [--build-number NUMBER]
#
# Apply replaces the iPhone, iPad and Watch screenshot sets with the current
# dark-first/light set and patches the localized version metadata.

require "base64"
require "digest"
require "json"
require "net/http"
require "openssl"
require "optparse"
require "uri"

API_ROOT = "https://api.appstoreconnect.apple.com"
BUNDLE_ID = ENV.fetch("APP_BUNDLE_ID", "guru.parso.ios-workout-app")

SCREENSHOT_FILES = {
  # Captioned by scripts/compose-store-pictures.py; the first three show in search.
  "APP_IPHONE_67" => %w[
    iphone-store-01-home.png
    iphone-store-02-workout.png
    iphone-store-03-science.png
    iphone-store-04-run.png
    iphone-store-05-muscles.png
    iphone-store-06-race.png
    iphone-store-07-yoga.png
    iphone-store-08-privacy.png
  ],
  "APP_IPAD_PRO_3GEN_129" => %w[
    ipad-store-01-home.png
    ipad-store-02-workout.png
    ipad-store-03-science.png
    ipad-store-04-run.png
    ipad-store-05-muscles.png
    ipad-store-06-race.png
    ipad-store-07-yoga.png
    ipad-store-08-privacy.png
  ],
  # watchOS has no light appearance; these are the bare Watch screens.
  "APP_WATCH_SERIES_10" => %w[
    watch-dark-watch-strength.png
    watch-dark-01-cardio.png
    watch-dark-watch-rest.png
  ]
}.freeze

LOCALIZED_SCREENSHOT_FILES = SCREENSHOT_FILES

# App Store locale => its text. languages.json is the one list of languages.
STORE_FILES = JSON.parse(File.read(File.join(__dir__, "..", "languages.json"))).fetch("languages").flat_map { |language|
  language.fetch("store").map { |locale| [locale, "#{language.fetch('store').first}.json"] }
}.to_h.freeze


class Api
  def initialize
    key = OpenSSL::PKey.read(File.read(ENV.fetch("ASC_KEY_PATH")))
    header = encode({ alg: "ES256", kid: ENV.fetch("ASC_KEY_ID"), typ: "JWT" })
    payload = encode({
      iss: ENV.fetch("ASC_ISSUER_ID"),
      aud: "appstoreconnect-v1",
      exp: Time.now.to_i + 900
    })
    der = key.sign("SHA256", "#{header}.#{payload}")
    values = OpenSSL::ASN1.decode(der).value.map(&:value)
    raw = values.map { |n| [n.to_s(16).rjust(64, "0")].pack("H*") }.join
    @token = "#{header}.#{payload}.#{encode(raw)}"
  end

  def get(path, params = {})
    uri = api_uri(path)
    uri.query = URI.encode_www_form(params) unless params.empty?
    request(Net::HTTP::Get.new(uri))
  end

  def post(path, body)
    uri = api_uri(path)
    req = Net::HTTP::Post.new(uri)
    req.body = JSON.generate(body)
    request(req)
  end

  def patch(path, body)
    uri = api_uri(path)
    req = Net::HTTP::Patch.new(uri)
    req.body = JSON.generate(body)
    request(req)
  end

  # Like post/patch, but a refusal is returned as [http_status, body] so that every
  # reason Apple gives can be shown.
  def try(verb, path, body)
    uri = api_uri(path)
    req = (verb == :post ? Net::HTTP::Post : Net::HTTP::Patch).new(uri)
    req["Authorization"] = "Bearer #{@token}"
    req["Content-Type"] = "application/json"
    req.body = JSON.generate(body)
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(req) }
    [response.code.to_i, response.body.to_s.empty? ? {} : JSON.parse(response.body)]
  end

  def delete(path)
    uri = api_uri(path)
    request(Net::HTTP::Delete.new(uri))
  end

  # Read-only lookup that returns [http_status, parsed_body] instead of exiting
  # on a non-2xx response. Used by the submission audit: a missing resource
  # (for example, no review screenshot yet) is an audit finding, not a crash.
  def optional_get(path, params = {})
    uri = api_uri(path)
    uri.query = URI.encode_www_form(params) unless params.empty?
    req = Net::HTTP::Get.new(uri)
    req["Authorization"] = "Bearer #{@token}"
    req["Content-Type"] = "application/json"
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(req) }
    body = response.body.to_s.empty? ? {} : JSON.parse(response.body)
    [response.code.to_i, body]
  rescue JSON::ParserError
    [response.code.to_i, { "raw" => response.body.to_s }]
  end

  private

  def api_uri(path)
    normalized = path.start_with?("/v1/", "/v2/") ? path : "/v1#{path}"
    URI("#{API_ROOT}#{normalized}")
  end

  def encode(value)
    Base64.urlsafe_encode64(value.is_a?(String) ? value : JSON.generate(value), padding: false)
  end

  def request(req)
    req["Authorization"] = "Bearer #{@token}"
    req["Content-Type"] = "application/json"
    uri = req.uri
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(req) }
    body = response.body.to_s.empty? ? {} : JSON.parse(response.body)
    return body if response.is_a?(Net::HTTPSuccess)

    warn "App Store Connect API #{req.method} #{uri.path} failed: #{response.code} #{response.body}"
    exit 1
  end
end

def app_record(api)
  response = api.get("/apps", { "filter[bundleId]" => BUNDLE_ID, "limit" => 1 })
  app = response.fetch("data", []).first
  abort "No App Store Connect app found for #{BUNDLE_ID}" unless app
  app
end

def versions(api, app)
  api.get("/apps/#{app.fetch('id')}/appStoreVersions", {
    "filter[platform]" => "IOS",
    "limit" => 50
  }).fetch("data", []).sort_by { |item| item.dig("attributes", "createdDate").to_s }.reverse
end

def localization(api, version, locale)
  response = api.get("/appStoreVersions/#{version.fetch('id')}/appStoreVersionLocalizations", {
    "limit" => 50
  })
  response.fetch("data", []).find { |item| item.dig("attributes", "locale") == locale }
end

def screenshot_sets(api, localization)
  api.get("/appStoreVersionLocalizations/#{localization.fetch('id')}/appScreenshotSets", {
    "limit" => 50,
    "include" => "appScreenshots"
  })
end

def inspect_listing(api)
  app = app_record(api)
  puts "App: #{app.dig('attributes', 'name')} (#{app.fetch('id')}) bundle=#{BUNDLE_ID}"
  builds = api.get("/builds", {
    "filter[app]" => app.fetch("id"),
    "limit" => 20,
    "sort" => "-uploadedDate"
  })
  puts "  TestFlight builds:"
  builds.fetch("data", []).each do |build|
    attrs = build.fetch("attributes")
    puts "    #{attrs['version']} (#{attrs['buildNumber']}) state=#{attrs['processingState']} uploaded=#{attrs['uploadedDate']} expires=#{attrs['expirationDate']}"
  end
  versions(api, app).each do |version|
    attrs = version.fetch("attributes")
    puts "  version #{attrs['versionString']} state=#{attrs['appStoreState']} id=#{version['id']} created=#{attrs['createdDate']}"
    localizations = api.get("/appStoreVersions/#{version.fetch('id')}/appStoreVersionLocalizations", { "limit" => 50 })
    localizations.fetch("data", []).each do |localization|
      locale = localization.dig("attributes", "locale")
      description = localization.dig("attributes", "description").to_s
      puts "    #{locale}: light-mode-note=#{description.include?('light mode support')}"
      sets = screenshot_sets(api, localization)
      included = sets.fetch("included", []).to_h { |item| [item.fetch("id"), item.dig("attributes", "fileName")] }
      sets.fetch("data", []).each do |set|
        screenshots = set.dig("relationships", "appScreenshots", "data") || []
        names = screenshots.map { |screenshot| included[screenshot.fetch("id")] || screenshot.fetch("id") }
        puts "      #{set.dig('attributes', 'screenshotDisplayType')} (#{names.length}): #{names.join(' | ')}"
      end
    end
  end
end

def audit_check(findings, status, label, detail = nil)
  findings << [status, label, detail]
  suffix = detail ? " — #{detail}" : ""
  puts(format("%-6s %s%s", status.to_s.upcase, label, suffix))
end

def included_index(body)
  (body["included"] || []).to_h { |item| [item["id"], item] }
end

def audit_local_listing(findings, metadata_dir)
  expected = STORE_FILES
  metadata = {}
  expected.each do |locale, filename|
    path = File.join(metadata_dir, filename)
    unless File.file?(path)
      audit_check(findings, :fail, "Local metadata #{locale}", "missing #{path}")
      next
    end
    data = JSON.parse(File.read(path))
    metadata[locale] = data
    %w[name subtitle description keywords promotionalText supportUrl marketingUrl privacyPolicyUrl].each do |key|
      audit_check(findings, :fail, "Local metadata #{locale} #{key}", "empty") if data[key].to_s.strip.empty?
    end
    limits = {
      "name" => 30, "subtitle" => 30, "keywords" => 100,
      "promotionalText" => 170, "description" => 4000
    }
    limits.each do |key, max|
      length = data[key].to_s.length
      audit_check(findings, length <= max ? :ok : :fail,
                  "Local metadata #{locale} #{key} length", "#{length}/#{max}")
    end
    audit_check(findings, data["keywords"].to_s.include?(" ") ? :fail : :ok,
                "Local metadata #{locale} keywords whitespace",
                data["keywords"].to_s.include?(" ") ? "keywords may not contain spaces" : "none")
    %w[supportUrl marketingUrl privacyPolicyUrl].each do |key|
      uri = URI(data[key].to_s) rescue nil
      audit_check(findings, uri && uri.scheme == "https" ? :ok : :fail,
                  "Local metadata #{locale} #{key} URL", data[key].to_s)
    end
  end
  metadata
end

def audit_listing(api, metadata_dir = "marketing")
  findings = []
  puts "== Local listing metadata =="
  local = audit_local_listing(findings, metadata_dir)

  app = app_record(api)
  app_id = app.fetch("id")
  app_attrs = app["attributes"] || {}
  puts "\n== App record =="
  audit_check(findings, app_attrs["bundleId"] == BUNDLE_ID ? :ok : :fail,
              "Bundle ID", app_attrs["bundleId"].to_s)
  audit_check(findings, app_attrs["name"].to_s.empty? ? :fail : :ok,
              "App name", app_attrs["name"].to_s)
  audit_check(findings, app_attrs["sku"].to_s.empty? ? :fail : :ok,
              "SKU", app_attrs["sku"].to_s)
  audit_check(findings, app_attrs["primaryLocale"].to_s.empty? ? :fail : :ok,
              "Primary locale", app_attrs["primaryLocale"].to_s)
  rights = app_attrs["contentRightsDeclaration"].to_s
  rights_detail = if rights == "USES_THIRD_PARTY_CONTENT"
                    "USES_THIRD_PARTY_CONTENT (free-exercise-db CC0; Wikimedia CC BY-SA attributed)"
                  elsif rights.empty?
                    "missing"
                  else
                    "#{rights} (app bundles licensed third-party exercise data and imagery)"
                  end
  audit_check(findings, rights == "USES_THIRD_PARTY_CONTENT" ? :ok : :fail,
              "Content rights declaration", rights_detail)
  audit_check(findings, app_attrs["isOrEverWasMadeForKids"].nil? ? :fail : :ok,
              "Made for Kids answer", app_attrs["isOrEverWasMadeForKids"].inspect)

  puts "\n== App information =="
  code, infos = api.optional_get("/apps/#{app_id}/appInfos", { "limit" => 50 })
  if code != 200 || (infos["data"] || []).empty?
    audit_check(findings, :fail, "App info", "HTTP #{code}")
  else
    info = (infos["data"] || []).find { |item| item.dig("attributes", "state") == "PREPARE_FOR_SUBMISSION" } || infos["data"].first
    info_id = info.fetch("id")
    audit_check(findings, :ok, "App info state", info.dig("attributes", "state").to_s)
    audit_check(findings, info.dig("attributes", "appStoreAgeRating").to_s.empty? ? :fail : :ok,
                "App Store age rating", info.dig("attributes", "appStoreAgeRating").to_s)
    code, age = api.optional_get("/appInfos/#{info_id}/ageRatingDeclaration")
    if code != 200 || age["data"].nil?
      audit_check(findings, :fail, "Age rating declaration", "HTTP #{code}")
    else
      attrs = age.dig("data", "attributes") || {}
      populated = attrs.values.any? { |v| !v.nil? }
      audit_check(findings, populated ? :ok : :fail, "Age rating declaration populated", populated.to_s)
      audit_check(findings, attrs["unrestrictedWebAccess"] == false ? :ok : :fail,
                  "Age rating unrestricted web access", attrs["unrestrictedWebAccess"].inspect)
      audit_check(findings, attrs["medicalOrTreatmentInformation"].to_s.empty? ? :fail : :ok,
                  "Age rating medical/treatment", attrs["medicalOrTreatmentInformation"].to_s)
      audit_check(findings, attrs["userGeneratedContent"].nil? ? :fail : :ok,
                  "Age rating user-generated content", attrs["userGeneratedContent"].inspect)
    end
    code, cat = api.optional_get("/appInfos/#{info_id}/primaryCategory")
    audit_check(findings, code == 200 && cat["data"] ? :ok : :fail,
                "Primary category", code == 200 && cat["data"] ? cat.dig("data", "id").to_s : "HTTP #{code}")
    code, locs = api.optional_get("/appInfos/#{info_id}/appInfoLocalizations", { "limit" => 50 })
    app_info_locs = (locs["data"] || []).to_h { |l| [l.dig("attributes", "locale"), l["attributes"] || {}] }
    local.each_key do |locale|
      live = app_info_locs[locale]
      if live.nil?
        audit_check(findings, :fail, "App info localization #{locale}", "missing")
        next
      end
      %w[name subtitle privacyPolicyUrl].each do |key|
        expected = local[locale][key]
        actual = live[key]
        audit_check(findings, expected == actual ? :ok : :fail,
                    "App info #{locale} #{key}", expected == actual ? "matches" : "live=#{actual.inspect} expected=#{expected.inspect}")
      end
    end
  end

  puts "\n== App Store version =="
  all_versions = versions(api, app)
  all_versions.each do |version|
    attrs = version["attributes"] || {}
    puts "  version #{attrs['versionString']} state=#{attrs['appStoreState']} id=#{version['id']} created=#{attrs['createdDate']}"
  end
  version = all_versions.find { |v| EDITABLE_STATES.include?(v.dig("attributes", "appStoreState")) } || all_versions.first
  if version.nil?
    audit_check(findings, :fail, "Editable App Store version", "none found")
    return findings
  end
  version_id = version.fetch("id")
  version_attrs = version["attributes"] || {}
  audit_check(findings, EDITABLE_STATES.include?(version_attrs["appStoreState"]) ? :ok : :fail,
              "Editable version state", version_attrs["appStoreState"].to_s)
  audit_check(findings, version_attrs["releaseType"].to_s.empty? ? :fail : :ok,
              "Version release type", version_attrs["releaseType"].to_s)
  audit_check(findings, version_attrs["copyright"].to_s.empty? ? :fail : :ok,
              "Version copyright", version_attrs["copyright"].to_s)

  code, build_resp = api.optional_get("/appStoreVersions/#{version_id}/build")
  attached_build = code == 200 ? build_resp["data"] : nil
  attached_build_id = attached_build&.dig("id")
  if attached_build
    build_id = attached_build.fetch("id")
    _code, build_detail = api.optional_get("/builds/#{build_id}", { "include" => "preReleaseVersion" })
    detail_build = build_detail["data"] || attached_build
    included = included_index(build_detail)
    pre_id = detail_build.dig("relationships", "preReleaseVersion", "data", "id")
    pre = included[pre_id] || (pre_id ? api.optional_get("/preReleaseVersions/#{pre_id}")[1]["data"] : nil)
    market = pre&.dig("attributes", "version").to_s
    audit_check(findings, market == version_attrs["versionString"] ? :ok : :fail,
                "Attached build marketing version", "build=#{market.inspect} version=#{version_attrs['versionString'].inspect}")
    audit_check(findings, detail_build.dig("attributes", "processingState") == "VALID" ? :ok : :fail,
                "Attached build processing state", detail_build.dig("attributes", "processingState").to_s)
  else
    audit_check(findings, :fail, "Build attached to App Store version",
                "no build attached (HTTP #{code})")
  end

  code, locs = api.optional_get("/appStoreVersions/#{version_id}/appStoreVersionLocalizations", { "limit" => 50 })
  live_locs = (locs["data"] || []).to_h { |l| [l.dig("attributes", "locale"), l] }
  local.each do |locale, expected|
    live = live_locs[locale]
    if live.nil?
      audit_check(findings, :fail, "Version localization #{locale}", "missing")
      next
    end
    attrs = live["attributes"] || {}
    %w[description keywords promotionalText supportUrl marketingUrl].each do |key|
      same = attrs[key] == expected[key]
      audit_check(findings, same ? :ok : :fail,
                  "Version #{locale} #{key}", same ? "matches" : "live differs from #{metadata_dir} source")
    end
    sets = screenshot_sets(api, live)
    included = sets.fetch("included", []).to_h { |item| [item.fetch("id"), item] }
    by_type = sets.fetch("data", []).to_h { |set| [set.dig("attributes", "screenshotDisplayType"), set] }
    SCREENSHOT_FILES.each do |display_type, expected_files|
      set = by_type[display_type]
      if set.nil?
        audit_check(findings, :fail, "Screenshots #{locale} #{display_type}", "missing screenshot set")
        next
      end
      screenshot_refs = set.dig("relationships", "appScreenshots", "data") || []
      names = screenshot_refs.map { |ref| included.dig(ref["id"], "attributes", "fileName").to_s }.sort
      complete = screenshot_refs.all? do |ref|
        included.dig(ref["id"], "attributes", "assetDeliveryState", "state") == "COMPLETE"
      end
      same = names == expected_files.sort
      audit_check(findings, same && complete ? :ok : :fail,
                  "Screenshots #{locale} #{display_type}",
                  same && complete ? "#{names.length} complete" : "names_match=#{same} complete=#{complete} live=#{names.join(',')}")
    end
  end

  code, review = api.optional_get("/appStoreVersions/#{version_id}/appStoreReviewDetail")
  review_attrs = code == 200 ? review["data"]&.dig("attributes") : nil
  if review_attrs.nil?
    audit_check(findings, :fail, "App Review detail", "missing (HTTP #{code})")
  else
    notes = review_attrs["notes"].to_s
    required_note_terms = ["Data Not Collected", "HealthKit", "Bluetooth", "contribution"]
    missing_terms = required_note_terms.reject { |term| notes.include?(term) }
    if notes.strip.empty?
      audit_check(findings, :fail, "App Review notes", "empty")
    elsif missing_terms.any?
      audit_check(findings, :fail, "App Review notes", "missing #{missing_terms.join(', ')}")
    else
      audit_check(findings, :ok, "App Review notes", "#{notes.length} chars; submission packet present")
    end
    audit_check(findings, review_attrs["demoAccountRequired"] == false ? :ok : :fail,
                "Demo account required", review_attrs["demoAccountRequired"].inspect)
    %w[contactFirstName contactLastName contactPhone contactEmail].each do |key|
      audit_check(findings, review_attrs[key].to_s.strip.empty? ? :fail : :ok,
                  "App Review #{key}", review_attrs[key].to_s.empty? ? "missing" : "present")
    end
  end

  puts "\n== Builds =="
  code, builds_resp = api.optional_get("/builds", {
    "filter[app]" => app_id,
    "limit" => 20,
    "sort" => "-uploadedDate",
    "include" => "preReleaseVersion",
    "fields[builds]" => "version,processingState,uploadedDate,expired,minOsVersion,usesNonExemptEncryption,buildAudienceType,preReleaseVersion",
    "fields[preReleaseVersions]" => "version,platform"
  })
  if code != 200
    audit_check(findings, :fail, "Builds lookup", "HTTP #{code}")
  end
  builds = builds_resp["data"] || []
  build_included = included_index(builds_resp)
  valid_builds = []
  builds.each do |build|
    attrs = build["attributes"] || {}
    pre = build_included.dig(build.dig("relationships", "preReleaseVersion", "data", "id"))
    market = pre&.dig("attributes", "version").to_s
    line = "#{market} (#{attrs['version']}) state=#{attrs['processingState']} expired=#{attrs['expired']} uploaded=#{attrs['uploadedDate']}"
    puts "  #{line}"
    next unless attrs["processingState"] == "VALID" && attrs["expired"] != true
    valid_builds << [market, attrs, build]
  end
  if valid_builds.empty?
    audit_check(findings, :fail, "Valid upload", "no unexpired VALID build")
  else
    latest_market, latest_attrs, = valid_builds.first
    audit_check(findings, latest_market == version_attrs["versionString"] ? :ok : :fail,
                "Latest valid build matches version string",
                "build=#{latest_market.inspect} version=#{version_attrs['versionString'].inspect}")
    matching = valid_builds.select { |market, _attrs, _build| market == version_attrs["versionString"] }
    audit_check(findings, matching.empty? ? :fail : :ok,
                "Valid build available for version #{version_attrs['versionString']}",
                matching.empty? ? "none" : "#{matching.length} matching build(s)")
    latest_build_id = valid_builds.first[2]["id"]
    audit_check(findings, attached_build_id == latest_build_id ? :ok : :fail,
                "Latest valid build attached to version",
                attached_build_id == latest_build_id ? "build #{latest_attrs['version']}" : "attached=#{attached_build_id.inspect} latest=#{latest_build_id.inspect}")
    audit_check(findings, latest_attrs["usesNonExemptEncryption"] == false ? :ok : :fail,
                "Export compliance (usesNonExemptEncryption false)",
                latest_attrs["usesNonExemptEncryption"].inspect)
    audit_check(findings, latest_attrs["minOsVersion"].to_s.empty? ? :fail : :ok,
                "Minimum OS version", latest_attrs["minOsVersion"].to_s)
    audience = latest_attrs["buildAudienceType"].to_s
    audit_check(findings, audience == "INTERNAL_ONLY" ? :fail : :ok,
                "Build App Store audience", audience.empty? ? "not reported" : audience)
  end

  puts "\n== In-App Purchases =="
  code, iaps = api.optional_get("/apps/#{app_id}/inAppPurchasesV2", { "limit" => 50 })
  if code != 200
    audit_check(findings, :fail, "In-App Purchases lookup", "HTTP #{code}")
  elsif (iaps["data"] || []).empty?
    audit_check(findings, :fail, "In-App Purchases", "no products found")
  else
    expected_product = "guru.parso.workout.support.dev"
    product = (iaps["data"] || []).find { |item| item.dig("attributes", "productId") == expected_product }
    if product.nil?
      audit_check(findings, :fail, "Contribution product #{expected_product}", "missing")
    else
      iap_id = product.fetch("id")
      attrs = product["attributes"] || {}
      audit_check(findings, :ok, "Contribution product found", "#{attrs['productId']} (#{attrs['inAppPurchaseType']})")
      audit_check(findings, %w[READY_TO_SUBMIT WAITING_FOR_REVIEW IN_REVIEW APPROVED].include?(attrs["state"]) ? :ok : :fail,
                  "Contribution product state", attrs["state"].to_s)
      audit_check(findings, attrs["reviewNote"].to_s.strip.empty? ? :fail : :ok,
                  "Contribution review note", attrs["reviewNote"].to_s.empty? ? "empty" : "#{attrs['reviewNote'].to_s.length} chars")
      code, locs_resp = api.optional_get("/v2/inAppPurchases/#{iap_id}/inAppPurchaseLocalizations", { "limit" => 50 })
      iap_locs = locs_resp["data"] || []
      audit_check(findings, iap_locs.empty? ? :fail : :ok, "Contribution localizations",
                  iap_locs.map { |l| l.dig("attributes", "locale") }.join(", "))
      audit_check(findings, iap_locs.none? { |l| l.dig("attributes", "name").to_s.strip.empty? || l.dig("attributes", "description").to_s.strip.empty? } ? :ok : :fail,
                  "Contribution localization copy", "name/description present")
      code, shot = api.optional_get("/v2/inAppPurchases/#{iap_id}/appStoreReviewScreenshot")
      shot_data = code == 200 ? shot["data"] : nil
      if shot_data.nil?
        audit_check(findings, :fail, "Contribution review screenshot", "missing (HTTP #{code})")
      else
        state = shot_data.dig("attributes", "assetDeliveryState", "state")
        audit_check(findings, state == "COMPLETE" ? :ok : :fail,
                    "Contribution review screenshot state", state.to_s)
      end
      code, price = api.optional_get("/v2/inAppPurchases/#{iap_id}/iapPriceSchedule", {
        "include" => "baseTerritory,manualPrices,automaticPrices"
      })
      if code != 200 || price["data"].nil?
        audit_check(findings, :fail, "Contribution price schedule", "missing (HTTP #{code})")
      else
        manual = price.dig("data", "relationships", "manualPrices", "data") || []
        automatic = price.dig("data", "relationships", "automaticPrices", "data") || []
        audit_check(findings, manual.any? || automatic.any? ? :ok : :fail,
                    "Contribution price schedule populated", "manual=#{manual.length} automatic=#{automatic.length}")
        schedule_id = price.dig("data", "id")
        code, manual_prices = api.optional_get(
          "/v1/inAppPurchasePriceSchedules/#{schedule_id}/manualPrices", {
            "include" => "inAppPurchasePricePoint",
            "fields[inAppPurchasePricePoints]" => "customerPrice",
            "limit" => 50
          })
        if code == 200
          included = included_index(manual_prices)
          prices = (manual_prices["data"] || []).map { |entry|
            point_id = entry.dig("relationships", "inAppPurchasePricePoint", "data", "id")
            included.dig(point_id, "attributes", "customerPrice")
          }.compact
          current_price = prices.any? { |value| format("%.2f", value.to_f) == "29.99" }
          audit_check(findings, current_price ? :ok : :fail,
                      "Contribution price is $29.99",
                      prices.empty? ? "no manual price points returned" : prices.join(", "))
        else
          audit_check(findings, :warn, "Contribution manual prices lookup", "HTTP #{code}")
        end
      end
      code, avail = api.optional_get("/v2/inAppPurchases/#{iap_id}/inAppPurchaseAvailability", {
        "include" => "availableTerritories",
        "limit[availableTerritories]" => 50
      })
      if code != 200 || avail["data"].nil?
        audit_check(findings, :fail, "Contribution availability", "missing (HTTP #{code})")
      else
        territories = avail.dig("data", "relationships", "availableTerritories", "data") || []
        audit_check(findings, territories.any? ? :ok : :fail,
                    "Contribution availability territories", "#{territories.length} linked")
      end
    end
  end

  puts "\n== Pricing, availability, and submissions =="
  code, price = api.optional_get("/apps/#{app_id}/appPriceSchedule", {
    "include" => "baseTerritory,manualPrices,automaticPrices",
    "limit[manualPrices]" => 10,
    "limit[automaticPrices]" => 10
  })
  if code != 200 || price["data"].nil?
    audit_check(findings, :fail, "App price schedule", "missing (HTTP #{code})")
  else
    manual = price.dig("data", "relationships", "manualPrices", "data") || []
    automatic = price.dig("data", "relationships", "automaticPrices", "data") || []
    audit_check(findings, manual.any? || automatic.any? ? :ok : :fail,
                "App price schedule populated", "manual=#{manual.length} automatic=#{automatic.length}")
  end
  code, avail = api.optional_get("/apps/#{app_id}/appAvailabilityV2", {
    "include" => "territoryAvailabilities",
    "limit[territoryAvailabilities]" => 50
  })
  if code != 200 || avail["data"].nil?
    audit_check(findings, :fail, "App availability", "missing (HTTP #{code})")
  else
    territories = avail.dig("data", "relationships", "territoryAvailabilities", "data") || []
    audit_check(findings, territories.any? ? :ok : :fail,
                "App availability territories", "#{territories.length} territories")
  end
  code, submissions = api.optional_get("/apps/#{app_id}/reviewSubmissions", { "limit" => 10 })
  if code == 200
    states = (submissions["data"] || []).map { |s| s.dig("attributes", "state") }
    audit_check(findings, :ok, "Review submissions", states.empty? ? "none yet" : states.join(", "))
  else
    audit_check(findings, :warn, "Review submissions lookup", "HTTP #{code}")
  end
  audit_check(findings, :manual, "App Privacy answers",
              "API does not expose app privacy; confirm Data Not Collected in App Store Connect")
  audit_check(findings, :manual, "Agreements / banking / tax",
              "API does not expose agreements; confirm Paid Applications agreement, banking, and tax are active")

  failures = findings.count { |status, _, _| status == :fail }
  warnings = findings.count { |status, _, _| status == :warn }
  puts "\n== Audit summary =="
  puts "failures=#{failures} warnings=#{warnings} manual=#{findings.count { |s, _, _| s == :manual }}"
  failures.zero?
end

EDITABLE_STATES = %w[
  PREPARE_FOR_SUBMISSION
  INVALID_BINARY
  REJECTED
  METADATA_REJECTED
  DEVELOPER_REJECTED
].freeze

def editable_version(api, app, requested_version)
  candidates = versions(api, app).select do |version|
    EDITABLE_STATES.include?(version.dig("attributes", "appStoreState"))
  end
  candidates = candidates.select { |v| v.dig("attributes", "versionString") == requested_version } if requested_version
  candidates.first
end

def create_version(api, app, version_string)
  source = versions(api, app).find { |version| version.dig("attributes", "appStoreState") == "READY_FOR_SALE" }
  attributes = {
    platform: "IOS",
    versionString: version_string,
    releaseType: source&.dig("attributes", "releaseType") || "MANUAL"
  }
  copyright = source&.dig("attributes", "copyright")
  attributes[:copyright] = copyright if copyright
  version = api.post("/appStoreVersions", {
    data: {
      type: "appStoreVersions",
      attributes: attributes,
      relationships: {
        app: { data: { type: "apps", id: app.fetch("id") } }
      }
    }
  }).fetch("data")
  puts "Created App Store version #{version_string} (#{version['id']})"
  sleep 3
  version
end

def ensure_localization(api, version, source_version, locale)
  existing = localization(api, version, locale)
  return existing if existing

  source = source_version ? localization(api, source_version, locale) : nil
  attributes = (source&.dig("attributes") || {}).slice(
    "description", "keywords", "promotionalText", "supportUrl", "marketingUrl", "whatsNew"
  )
  attributes[:locale] = locale
  api.post("/appStoreVersionLocalizations", {
    data: {
      type: "appStoreVersionLocalizations",
      attributes: attributes,
      relationships: {
        appStoreVersion: { data: { type: "appStoreVersions", id: version.fetch("id") } }
      }
    }
  }).fetch("data")
end

def ensure_app_info_localization(api, app, locale, metadata)
  infos = api.get("/apps/#{app.fetch('id')}/appInfos", { "limit" => 50 }).fetch("data", [])
  abort "No App Info record found for #{BUNDLE_ID}" if infos.empty?
  info = infos.find { |item| item.dig("attributes", "state") == "PREPARE_FOR_SUBMISSION" } || infos.first
  localizations = api.get("/appInfos/#{info.fetch('id')}/appInfoLocalizations", {
    "limit" => 50
  }).fetch("data", [])
  existing = localizations.find { |item| item.dig("attributes", "locale") == locale }
  if existing
    current = existing["attributes"] || {}
    attributes = {}
    attributes[:name] = metadata["name"] if metadata["name"] && metadata["name"] != current["name"]
    attributes[:subtitle] = metadata["subtitle"] if metadata["subtitle"] && metadata["subtitle"] != current["subtitle"]
    attributes[:privacyPolicyUrl] = metadata["privacyPolicyUrl"] if metadata["privacyPolicyUrl"] && metadata["privacyPolicyUrl"] != current["privacyPolicyUrl"]
    unless attributes.empty?
      api.patch("/appInfoLocalizations/#{existing.fetch('id')}", {
        data: {
          type: "appInfoLocalizations",
          id: existing.fetch("id"),
          attributes: attributes
        }
      })
    end
    return existing
  end

  attributes = {
    locale: locale,
    name: metadata["name"] || "Cladiron"
  }
  attributes[:subtitle] = metadata["subtitle"] if metadata["subtitle"]
  attributes[:privacyPolicyUrl] = metadata["privacyPolicyUrl"] if metadata["privacyPolicyUrl"]
  api.post("/appInfoLocalizations", {
    data: {
      type: "appInfoLocalizations",
      attributes: attributes,
      relationships: {
        appInfo: { data: { type: "appInfos", id: info.fetch("id") } }
      }
    }
  }).fetch("data")
end

def ensure_set(api, localization, display_type)
  response = api.get("/appStoreVersionLocalizations/#{localization.fetch('id')}/appScreenshotSets", {
    "filter[screenshotDisplayType]" => display_type,
    "limit" => 50
  })
  set = response.fetch("data", []).first
  return set if set

  api.post("/appScreenshotSets", {
    data: {
      type: "appScreenshotSets",
      attributes: { screenshotDisplayType: display_type },
      relationships: {
        appStoreVersionLocalization: {
          data: { type: "appStoreVersionLocalizations", id: localization.fetch("id") }
        }
      }
    }
  }).fetch("data")
end

def delete_set_screenshots(api, set_id)
  response = api.get("/appScreenshotSets/#{set_id}/appScreenshots", { "limit" => 50 })
  response.fetch("data", []).each do |screenshot|
    api.delete("/appScreenshots/#{screenshot.fetch('id')}")
  end
end

def upload_screenshot(api, set_id, path)
  bytes = File.binread(path)
  reservation = api.post("/appScreenshots", {
    data: {
      type: "appScreenshots",
      attributes: {
        fileName: File.basename(path),
        fileSize: bytes.bytesize
      },
      relationships: {
        appScreenshotSet: {
          data: { type: "appScreenshotSets", id: set_id }
        }
      }
    }
  }).fetch("data")
  screenshot_id = reservation.fetch("id")
  operations = reservation.dig("attributes", "uploadOperations") || []

  operations.each do |operation|
    offset = operation.fetch("offset")
    length = operation.fetch("length")
    uri = URI(operation.fetch("url"))
    req = Net::HTTPGenericRequest.new(operation.fetch("method"), true, true, uri.request_uri)
    operation.fetch("requestHeaders", []).each { |header| req[header.fetch("name")] = header.fetch("value") }
    req.body = bytes.byteslice(offset, length)
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https") { |http| http.request(req) }
    unless response.is_a?(Net::HTTPSuccess)
      abort "Upload of #{File.basename(path)} failed: #{response.code} #{response.body}"
    end
  end

  api.patch("/appScreenshots/#{screenshot_id}", {
    data: {
      type: "appScreenshots",
      id: screenshot_id,
      attributes: {
        uploaded: true,
        sourceFileChecksum: Digest::MD5.hexdigest(bytes)
      }
    }
  })

  deadline = Time.now + 120
  loop do
    state = api.get("/appScreenshots/#{screenshot_id}").dig("data", "attributes", "assetDeliveryState", "state")
    return if state == "COMPLETE"
    abort "Screenshot #{File.basename(path)} processing failed: #{state}" if %w[FAILED INVALID].include?(state)
    abort "Timed out waiting for #{File.basename(path)} to finish processing" if Time.now > deadline
    sleep 2
  end
end

def apply_listing(
  api,
  screenshots_dir,
  locale,
  requested_version,
  create_version_string,
  metadata,
  localized,
  metadata_only
)
  file_list = SCREENSHOT_FILES
  unless metadata_only
    required = file_list.values.flatten
    missing = required.reject { |name| File.file?(File.join(screenshots_dir, name)) }
    abort "Missing screenshots: #{missing.join(', ')}" unless missing.empty?
  end

  app = app_record(api)
  source_version = versions(api, app).find { |version| version.dig("attributes", "appStoreState") == "READY_FOR_SALE" }
  version = editable_version(api, app, requested_version)
  if version.nil?
    abort "No editable App Store version found for #{BUNDLE_ID}; pass --create-version VERSION" unless create_version_string
    version = create_version(api, app, create_version_string)
  end
  puts "Updating version #{version.dig('attributes', 'versionString')} (#{version['id']})"
  # App Information owns the localized app name. Create it before adding the
  # version localization: otherwise App Store Connect auto-creates the
  # version localization with the primary name and rejects the request with a
  # duplicate-name conflict (seen for en-GB "Voxglass").
  if metadata && (metadata["name"] || metadata["subtitle"] || metadata["privacyPolicyUrl"])
    ensure_app_info_localization(api, app, locale, metadata)
    puts "Updated #{locale} App Information"
  end
  localization = ensure_localization(api, version, source_version, locale)
  abort "No #{locale} localization found" unless localization

  if metadata
    attributes = metadata.slice(
      "description", "keywords", "promotionalText", "supportUrl", "marketingUrl", "whatsNew"
    ).compact
    unless attributes.empty?
      api.patch("/appStoreVersionLocalizations/#{localization.fetch('id')}", {
        data: {
          type: "appStoreVersionLocalizations",
          id: localization.fetch("id"),
          attributes: attributes
        }
      })
      puts "Updated #{locale} version metadata"
    end
  end

  unless metadata_only
    file_list.each do |display_type, files|
      set = ensure_set(api, localization, display_type)
      delete_set_screenshots(api, set.fetch("id"))
      files.each do |name|
        puts "Uploading #{display_type} #{name}"
        upload_screenshot(api, set.fetch("id"), File.join(screenshots_dir, name))
      end
    end
    # Drop legacy display types (for example the old 6.5" iPhone set) so the
    # listing has one current set per device size.
    screenshot_sets(api, localization).fetch("data", []).each do |set|
      type = set.dig("attributes", "screenshotDisplayType")
      next if file_list.key?(type)
      api.delete("/appScreenshotSets/#{set.fetch('id')}")
      puts "Removed legacy #{type} screenshot set"
    end
    puts "App Store screenshots updated"
  end
end

# The optional contribution's name and description, where a language has none yet.
def ensure_contribution_localization(api, app, locale, metadata)
  return unless metadata["supporterName"] && metadata["supporterDescription"]
  iap_id = contribution_product(api, app).fetch("id")
  existing = api.get("/v2/inAppPurchases/#{iap_id}/inAppPurchaseLocalizations", { "limit" => 50 }).fetch("data", [])
  return if existing.any? { |item| item.dig("attributes", "locale") == locale }
  api.post("/inAppPurchaseLocalizations", {
    data: {
      type: "inAppPurchaseLocalizations",
      attributes: { locale: locale, name: metadata["supporterName"], description: metadata["supporterDescription"] },
      relationships: { inAppPurchaseV2: { data: { type: "inAppPurchases", id: iap_id } } }
    }
  })
  puts "Added #{locale} contribution text"
end

def apply_all_languages(api, directory = "marketing")
  app = app_record(api)
  STORE_FILES.each do |locale, file|
    metadata = JSON.parse(File.read(File.join(directory, file)))
    apply_listing(api, nil, locale, nil, nil, metadata, true, true)
    ensure_contribution_localization(api, app, locale, metadata)
  end
end

# Compares the App Store with languages.json and the text in marketing/.
def check_languages(api, directory = "marketing")
  app = app_record(api)
  missing = []
  version = editable_version(api, app, nil) || versions(api, app).first
  abort "No App Store version found for #{BUNDLE_ID}" unless version
  live = api.get("/appStoreVersions/#{version.fetch('id')}/appStoreVersionLocalizations", { "limit" => 50 })
            .fetch("data", []).to_h { |item| [item.dig("attributes", "locale"), item.fetch("attributes")] }
  iap_id = contribution_product(api, app).fetch("id")
  contribution = api.get("/v2/inAppPurchases/#{iap_id}/inAppPurchaseLocalizations", { "limit" => 50 })
                    .fetch("data", []).map { |item| item.dig("attributes", "locale") }
  STORE_FILES.each do |locale, file|
    expected = JSON.parse(File.read(File.join(directory, file)))
    if live[locale].nil?
      missing << "#{locale}: not on the App Store"
    elsif live[locale]["description"].to_s.strip != expected["description"].strip
      missing << "#{locale}: App Store text differs from marketing/#{file}"
    end
    missing << "#{locale}: contribution has no text" unless contribution.include?(locale)
  end
  (live.keys - STORE_FILES.keys).each { |locale| missing << "#{locale}: on the App Store but not in languages.json" }
  puts "App Store version #{version.dig('attributes', 'versionString')}: #{live.keys.sort.join(', ')}"
  abort "Languages to fix:\n  #{missing.join("\n  ")}" unless missing.empty?
  puts "Every language is on the App Store with current text"
end

def rename_version(api, from, to)
  app = app_record(api)
  version = versions(api, app).find { |item| item.dig("attributes", "versionString") == from }
  abort "No App Store version #{from} found for #{BUNDLE_ID}" unless version
  state = version.dig("attributes", "appStoreState")
  abort "Version #{from} is #{state}, not PREPARE_FOR_SUBMISSION" unless state == "PREPARE_FOR_SUBMISSION"
  api.patch("/appStoreVersions/#{version.fetch('id')}", {
    data: {
      type: "appStoreVersions",
      id: version.fetch("id"),
      attributes: { versionString: to }
    }
  })
  puts "Renamed App Store version #{from} to #{to}"
end

def remove_listing(api, locale, confirmation)
  abort "Type UPDATE in confirm to remove a localization" unless confirmation == "UPDATE"
  app = app_record(api)
  version = editable_version(api, app, nil)
  abort "No editable App Store version found for #{BUNDLE_ID}" unless version

  localization = localization(api, version, locale)
  if localization
    api.delete("/appStoreVersionLocalizations/#{localization.fetch('id')}")
    puts "Deleted #{locale} version localization"
  else
    puts "No #{locale} version localization"
  end

  infos = api.get("/apps/#{app.fetch('id')}/appInfos", { "limit" => 50 }).fetch("data", [])
  infos.each do |info|
    localizations = api.get("/appInfos/#{info.fetch('id')}/appInfoLocalizations", {
      "limit" => 50
    }).fetch("data", [])
    app_info = localizations.find { |item| item.dig("attributes", "locale") == locale }
    next unless app_info
    api.delete("/appInfoLocalizations/#{app_info.fetch('id')}")
    puts "Deleted #{locale} App Information localization"
  end
end

def review_notes_from_metadata(path)
  text = File.read(path)
  section = text.split(/^## Review Notes\s*$/, 2)[1]
  abort "No Review Notes section in #{path}" unless section
  match = section.match(/```text\s*\n(.*?)\n```/m)
  abort "No Review Notes text block in #{path}" unless match
  notes = match[1].strip
  abort "App Review notes exceed 4000 bytes (#{notes.bytesize})" if notes.bytesize > 4000
  notes
end

def patch_review_notes(api, version, notes)
  code, response = api.optional_get("/appStoreVersions/#{version.fetch('id')}/appStoreReviewDetail")
  existing = code == 200 ? response["data"] : nil
  if existing
    api.patch("/appStoreReviewDetails/#{existing.fetch('id')}", {
      data: {
        type: "appStoreReviewDetails",
        id: existing.fetch("id"),
        attributes: { notes: notes }
      }
    })
    puts "Updated App Review notes (#{notes.length} chars)"
  else
    api.post("/appStoreReviewDetails", {
      data: {
        type: "appStoreReviewDetails",
        attributes: { notes: notes },
        relationships: {
          appStoreVersion: { data: { type: "appStoreVersions", id: version.fetch("id") } }
        }
      }
    })
    puts "Created App Review notes (#{notes.length} chars)"
  end
end

def contribution_product(api, app)
  response = api.get("/apps/#{app.fetch('id')}/inAppPurchasesV2", { "limit" => 50 })
  product = response.fetch("data", []).find do |item|
    item.dig("attributes", "productId") == "guru.parso.workout.support.dev"
  end
  abort "Contribution product guru.parso.workout.support.dev not found" unless product
  product
end

def upload_in_app_purchase_review_screenshot(api, iap_id, path)
  code, response = api.optional_get("/v2/inAppPurchases/#{iap_id}/appStoreReviewScreenshot")
  existing = code == 200 ? response["data"] : nil
  if existing
    state = existing.dig("attributes", "assetDeliveryState", "state")
    api.delete("/v1/inAppPurchaseAppStoreReviewScreenshots/#{existing.fetch('id')}")
    puts "Removed previous contribution review screenshot (state=#{state})"
  end

  bytes = File.binread(path)
  reservation = api.post("/v1/inAppPurchaseAppStoreReviewScreenshots", {
    data: {
      type: "inAppPurchaseAppStoreReviewScreenshots",
      attributes: {
        fileName: File.basename(path),
        fileSize: bytes.bytesize
      },
      relationships: {
        inAppPurchaseV2: {
          data: { type: "inAppPurchases", id: iap_id }
        }
      }
    }
  }).fetch("data")
  screenshot_id = reservation.fetch("id")
  (reservation.dig("attributes", "uploadOperations") || []).each do |operation|
    offset = operation.fetch("offset")
    length = operation.fetch("length")
    uri = URI(operation.fetch("url"))
    req = Net::HTTPGenericRequest.new(operation.fetch("method"), true, true, uri.request_uri)
    operation.fetch("requestHeaders", []).each { |header| req[header.fetch("name")] = header.fetch("value") }
    req.body = bytes.byteslice(offset, length)
    upload_response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https") { |http| http.request(req) }
    unless upload_response.is_a?(Net::HTTPSuccess)
      abort "Upload of #{File.basename(path)} failed: #{upload_response.code} #{upload_response.body}"
    end
  end
  api.patch("/v1/inAppPurchaseAppStoreReviewScreenshots/#{screenshot_id}", {
    data: {
      type: "inAppPurchaseAppStoreReviewScreenshots",
      id: screenshot_id,
      attributes: {
        uploaded: true,
        sourceFileChecksum: Digest::MD5.hexdigest(bytes)
      }
    }
  })
  deadline = Time.now + 120
  loop do
    state = api.get("/v1/inAppPurchaseAppStoreReviewScreenshots/#{screenshot_id}")
               .dig("data", "attributes", "assetDeliveryState", "state")
    if state == "COMPLETE"
      puts "Uploaded contribution review screenshot #{File.basename(path)}"
      return
    end
    abort "Contribution review screenshot processing failed: #{state}" if %w[FAILED INVALID].include?(state)
    abort "Timed out waiting for contribution review screenshot to process" if Time.now > deadline
    sleep 2
  end
end

def submission_metadata(api, metadata_path, iap_note_path, iap_screenshot_path, content_rights)
  app = app_record(api)
  if content_rights
    allowed = %w[USES_THIRD_PARTY_CONTENT DOES_NOT_USE_THIRD_PARTY_CONTENT]
    abort "Invalid content rights value: #{content_rights}" unless allowed.include?(content_rights)
    api.patch("/apps/#{app.fetch('id')}", {
      data: {
        type: "apps",
        id: app.fetch("id"),
        attributes: { contentRightsDeclaration: content_rights }
      }
    })
    puts "Set content rights declaration to #{content_rights}"
  end
  if metadata_path
    version = editable_version(api, app, nil)
    abort "No editable App Store version found for #{BUNDLE_ID}" unless version
    patch_review_notes(api, version, review_notes_from_metadata(metadata_path))
  end
  if iap_note_path || iap_screenshot_path
    product = contribution_product(api, app)
    iap_id = product.fetch("id")
    if iap_note_path
      note = File.read(iap_note_path).strip
      abort "IAP review note is empty" if note.empty?
      api.patch("/v2/inAppPurchases/#{iap_id}", {
        data: {
          type: "inAppPurchases",
          id: iap_id,
          attributes: { reviewNote: note }
        }
      })
      puts "Updated contribution review note (#{note.length} chars)"
    end
    upload_in_app_purchase_review_screenshot(api, iap_id, iap_screenshot_path) if iap_screenshot_path
  end
end

def update_iap_price(api, price, territory, confirm)
  abort "Type UPDATE in --confirm to change the contribution price" unless confirm == "UPDATE"
  target_price = format("%.2f", price.to_f)
  abort "Price must be positive" unless price.to_f > 0
  app = app_record(api)
  product = contribution_product(api, app)
  iap_id = product.fetch("id")
  point = nil
  path = "/v2/inAppPurchases/#{iap_id}/pricePoints"
  params = { "filter[territory]" => territory, "limit" => 200 }
  pages = 0
  seen = 0
  sample_prices = []
  loop do
    code, points = api.optional_get(path, params)
    abort "Could not list IAP price points (HTTP #{code})" unless code == 200
    pages += 1
    rows = points["data"] || []
    seen += rows.length
    sample_prices.concat(rows.first(3).map { |item| item.dig("attributes", "customerPrice") })
    point = rows.find { |item|
      format("%.2f", item.dig("attributes", "customerPrice").to_f) == target_price
    }
    break if point
    next_link = points.dig("links", "next")
    break if next_link.to_s.empty?
    uri = URI.parse(next_link)
    path = uri.path
    params = URI.decode_www_form(uri.query.to_s).to_h
  end
  unless point
    abort "No price point #{target_price} found for #{territory} " \
          "(pages=#{pages} points=#{seen} sample=#{sample_prices.uniq.join(', ')})"
  end
  point_id = point.fetch("id")
  payload = {
    data: {
      type: "inAppPurchasePriceSchedules",
      relationships: {
        inAppPurchase: {
          data: { type: "inAppPurchases", id: iap_id }
        },
        baseTerritory: {
          data: { type: "territories", id: territory }
        },
        manualPrices: {
          data: [{ type: "inAppPurchasePrices", id: "${price-1}" }]
        }
      }
    },
    included: [
      {
        type: "inAppPurchasePrices",
        id: "${price-1}",
        attributes: { startDate: nil, endDate: nil },
        relationships: {
          inAppPurchaseV2: {
            data: { type: "inAppPurchases", id: iap_id }
          },
          inAppPurchasePricePoint: {
            data: { type: "inAppPurchasePricePoints", id: point_id }
          }
        }
      }
    ]
  }
  api.post("/v1/inAppPurchasePriceSchedules", payload)
  puts "Updated contribution price to $#{target_price} (#{territory}, price point #{point_id})"
end

def territory_availabilities(api, app)
  code, availability = api.optional_get("/apps/#{app.fetch('id')}/appAvailabilityV2")
  abort "App availability is missing (HTTP #{code})" unless code == 200 && availability["data"]
  api.get("/v2/appAvailabilities/#{availability.dig('data', 'id')}/territoryAvailabilities",
          { "include" => "territory", "limit" => 200 }).fetch("data", [])
end

# Where the app is offered, and what App Store Connect says stands in the way there.
def show_availability(api)
  app = app_record(api)
  areas = territory_availabilities(api, app)
  on, off = areas.partition { |area| area.dig("attributes", "available") }
  name = ->(area) { area.dig("relationships", "territory", "data", "id").to_s }
  puts "Offered in #{on.length} territories; not offered in: #{off.map(&name).sort.join(', ')}"
  areas.group_by { |area| area.dig("attributes", "contentStatuses") }.each do |statuses, group|
    puts "Status #{Array(statuses).join(', ')}: #{group.length} (#{group.map(&name).sort.first(40).join(' ')})"
  end
  china = areas.find { |area| name.call(area) == "CHN" }
  puts "China mainland: #{china && china['attributes'].inspect}"
  version = editable_version(api, app, nil)
  if version
    _, detail = api.optional_get("/appStoreVersions/#{version.fetch('id')}/appStoreReviewDetail",
                                 { "include" => "appStoreReviewAttachments" })
    files = detail["included"] || []
    puts "Review attachments: #{files.length} #{files.map { |f| f['attributes'].slice('fileSize', 'assetDeliveryState') }.inspect}"
    contact = detail.dig("data", "attributes") || {}
    complete = %w[contactFirstName contactLastName contactPhone contactEmail].none? { |key| contact[key].to_s.empty? }
    puts "Review contact complete: #{complete}, demo account required: #{contact['demoAccountRequired']}"
    puts "Release: #{version['attributes'].slice('releaseType', 'appStoreState', 'versionString').inspect}"
  end
  product = contribution_product(api, app)
  code, sale = api.optional_get("/v2/inAppPurchases/#{product.fetch('id')}/inAppPurchaseAvailability")
  if code == 200 && sale["data"]
    ids = api.get("/inAppPurchaseAvailabilities/#{sale.dig('data', 'id')}/availableTerritories", { "limit" => 200 })
             .fetch("data", []).map { |area| area["id"] }
    puts "Contribution offered in #{ids.length} territories, China mainland: #{ids.include?('CHN')}"
  end
  code, body = api.optional_get("/v2/inAppPurchases/#{product.fetch('id')}/versions")
  puts "Contribution versions: HTTP #{code} #{(body['data'] || body['errors'] || []).map { |v| v.slice('type', 'attributes', 'detail') }.inspect}"
end

# Offers the app and the contribution in mainland China, or takes both out.
def set_china(api, offered)
  app = app_record(api)
  china = territory_availabilities(api, app).find { |area| area.dig("relationships", "territory", "data", "id") == "CHN" }
  abort "China mainland is not in the availability list" unless china
  if china.dig("attributes", "available") != offered
    api.patch("/territoryAvailabilities/#{china.fetch('id')}", {
      data: { type: "territoryAvailabilities", id: china.fetch("id"), attributes: { available: offered } }
    })
  end
  product = contribution_product(api, app)
  sale = api.get("/v2/inAppPurchases/#{product.fetch('id')}/inAppPurchaseAvailability").fetch("data")
  ids = api.get("/inAppPurchaseAvailabilities/#{sale.fetch('id')}/availableTerritories", { "limit" => 200 })
           .fetch("data", []).map { |area| area["id"] }
  if ids.include?("CHN") != offered
    api.post("/inAppPurchaseAvailabilities", {
      data: {
        type: "inAppPurchaseAvailabilities",
        attributes: { availableInNewTerritories: sale.dig("attributes", "availableInNewTerritories") },
        relationships: {
          inAppPurchase: { data: { type: "inAppPurchases", id: product.fetch("id") } },
          availableTerritories: { data: (offered ? ids + ["CHN"] : ids - ["CHN"]).map { |id| { type: "territories", id: id } } }
        }
      }
    })
  end
  show_availability(api)
end

def print_refusal(what, code, body)
  puts "REFUSED #{what} (HTTP #{code})"
  (body["errors"] || []).each do |error|
    puts "  - #{error['code']}: #{error['detail']}"
    (error.dig("meta", "associatedErrors") || {}).each do |place, reasons|
      reasons.each { |reason| puts "    #{place}: #{reason['code']}: #{reason['detail']}" }
    end
  end
end

# Puts the version and the contribution in one submission. CHECK stops there and removes
# the draft items again, so Apple's own validation shows what is missing; SUBMIT sends it.
def submit_for_review(api, confirm)
  abort "confirm must be CHECK or SUBMIT" unless %w[CHECK SUBMIT].include?(confirm)
  app = app_record(api)
  version = editable_version(api, app, nil) or abort "No editable App Store version"
  product = contribution_product(api, app)
  purchases = api.get("/v2/inAppPurchases/#{product.fetch('id')}/versions").fetch("data", [])
  puts "Contribution versions: #{purchases.map { |item| item['attributes'] }.inspect}"
  # A withdrawn submission leaves the contribution as developer rejected.
  purchase = purchases.find { |item| %w[PREPARE_FOR_SUBMISSION DEVELOPER_REJECTED].include?(item.dig("attributes", "state")) }
  abort "The contribution has no version to submit" unless purchase
  drafts = api.get("/apps/#{app.fetch('id')}/reviewSubmissions",
                   { "filter[platform]" => "IOS", "filter[state]" => "READY_FOR_REVIEW" }).fetch("data", [])
  draft = drafts.first || api.post("/reviewSubmissions", {
    data: {
      type: "reviewSubmissions", attributes: { platform: "IOS" },
      relationships: { app: { data: { type: "apps", id: app.fetch("id") } } }
    }
  }).fetch("data")
  api.get("/reviewSubmissions/#{draft.fetch('id')}/items").fetch("data", [])
     .each { |item| api.delete("/reviewSubmissionItems/#{item.fetch('id')}") }
  added = [["appStoreVersion", version], ["inAppPurchaseVersion", purchase]].map do |relation, resource|
    code, body = api.try(:post, "/reviewSubmissionItems", {
      data: {
        type: "reviewSubmissionItems",
        relationships: {
          reviewSubmission: { data: { type: "reviewSubmissions", id: draft.fetch("id") } },
          relation => { data: { type: resource.fetch("type"), id: resource.fetch("id") } }
        }
      }
    })
    next print_refusal(relation, code, body) unless code == 201
    puts "Accepted #{relation}: #{body.dig('data', 'attributes').inspect}"
    body.dig("data", "id")
  end
  if confirm == "CHECK" || added.any?(&:nil?)
    added.compact.each { |id| api.delete("/reviewSubmissionItems/#{id}") }
    puts "Nothing was submitted"
    exit(added.any?(&:nil?) ? 1 : 0)
  end
  code, body = api.try(:patch, "/reviewSubmissions/#{draft.fetch('id')}", {
    data: { type: "reviewSubmissions", id: draft.fetch("id"), attributes: { submitted: true } }
  })
  unless code == 200
    print_refusal("submission", code, body)
    exit 1
  end
  puts "Submitted: #{body.dig('data', 'attributes').inspect}"
end

# Takes a submission that Apple has not started on out of the queue again.
def withdraw_submission(api)
  app = app_record(api)
  waiting = api.get("/apps/#{app.fetch('id')}/reviewSubmissions",
                    { "filter[platform]" => "IOS", "filter[state]" => "WAITING_FOR_REVIEW" }).fetch("data", [])
  abort "No submission is waiting for review" if waiting.empty?
  waiting.each do |submission|
    code, body = api.try(:patch, "/reviewSubmissions/#{submission.fetch('id')}", {
      data: { type: "reviewSubmissions", id: submission.fetch("id"), attributes: { canceled: true } }
    })
    unless code == 200
      print_refusal("withdrawal", code, body)
      exit 1
    end
    puts "Withdrawn: #{body.dig('data', 'attributes').inspect}"
  end
end

def sync_version(api, requested_build_number)
  app = app_record(api)
  response = api.get("/builds", {
    "filter[app]" => app.fetch("id"),
    "limit" => 50,
    "sort" => "-uploadedDate",
    "include" => "preReleaseVersion",
    "fields[builds]" => "version,processingState,uploadedDate,expired,buildAudienceType,preReleaseVersion",
    "fields[preReleaseVersions]" => "version,platform"
  })
  included = (response["included"] || []).to_h { |item| [item["id"], item] }
  valid = response.fetch("data", []).filter_map do |build|
    attrs = build["attributes"] || {}
    next unless attrs["processingState"] == "VALID" && attrs["expired"] != true
    next if attrs["buildAudienceType"] == "INTERNAL_ONLY"
    next if requested_build_number && attrs["version"].to_s != requested_build_number.to_s
    pre = included[build.dig("relationships", "preReleaseVersion", "data", "id")]
    market = pre&.dig("attributes", "version").to_s
    next if market.empty?
    [market, attrs, build]
  end
  selected = valid.first
  abort "No unexpired VALID TestFlight build found#{requested_build_number ? " for build #{requested_build_number}" : ""}" unless selected
  market, attrs, build = selected
  version = editable_version(api, app, nil)
  abort "No editable App Store version found for #{BUNDLE_ID}" unless version
  version_id = version.fetch("id")
  current = version.dig("attributes", "versionString")
  if current != market
    api.patch("/appStoreVersions/#{version_id}", {
      data: {
        type: "appStoreVersions",
        id: version_id,
        attributes: { versionString: market }
      }
    })
    puts "Renamed App Store version #{current} to #{market}"
  end
  api.patch("/appStoreVersions/#{version_id}/relationships/build", {
    data: { type: "builds", id: build.fetch("id") }
  })
  puts "Attached TestFlight build #{market} (#{attrs['version']}) to App Store version #{market}"
end

options = {
  locale: "en-US",
  version: nil,
  to_version: nil,
  screenshots: nil,
  create_version: nil,
  metadata: nil,
  localized: false,
  confirm: nil,
  iap_note: nil,
  iap_screenshot: nil,
  content_rights: nil,
  build_number: nil,
  price: nil,
  territory: "USA"
}
command = ARGV.shift
OptionParser.new do |parser|
  parser.on("--screenshots DIR") { |value| options[:screenshots] = value }
  parser.on("--locale LOCALE") { |value| options[:locale] = value }
  parser.on("--version VERSION") { |value| options[:version] = value }
  parser.on("--to-version VERSION") { |value| options[:to_version] = value }
  parser.on("--create-version VERSION") { |value| options[:create_version] = value }
  parser.on("--metadata FILE") { |value| options[:metadata] = value }
  parser.on("--localized") { options[:localized] = true }
  parser.on("--metadata-only") { options[:metadata_only] = true }
  parser.on("--iap-note FILE") { |value| options[:iap_note] = value }
  parser.on("--iap-screenshot FILE") { |value| options[:iap_screenshot] = value }
  parser.on("--content-rights VALUE") { |value| options[:content_rights] = value }
  parser.on("--build-number NUMBER") { |value| options[:build_number] = value }
  parser.on("--price PRICE") { |value| options[:price] = value }
  parser.on("--territory TERRITORY") { |value| options[:territory] = value }
  parser.on("--confirm WORD") { |value| options[:confirm] = value }
end.parse!

api = Api.new

case command
when "inspect"
  inspect_listing(api)
when "audit"
  exit(audit_listing(api, options[:metadata] ? File.dirname(options[:metadata]) : "marketing") ? 0 : 1)
when "apply"
  abort "--screenshots is required for apply" unless options[:screenshots]
  metadata = options[:metadata] ? JSON.parse(File.read(options[:metadata])) : nil
  apply_listing(
    api,
    options[:screenshots],
    options[:locale],
    options[:version],
    options[:create_version],
    metadata,
    options[:localized],
    options[:metadata_only]
  )
when "apply-all-languages"
  apply_all_languages(api)
when "check-languages"
  check_languages(api)
when "rename-version"
  abort "--version and --to-version are required" unless options[:version] && options[:to_version]
  rename_version(api, options[:version], options[:to_version])
when "submission-metadata"
  submission_metadata(
    api,
    options[:metadata],
    options[:iap_note],
    options[:iap_screenshot],
    options[:content_rights]
  )
when "update-iap-price"
  abort "--price is required" unless options[:price]
  update_iap_price(api, options[:price], options[:territory], options[:confirm])
when "availability"
  show_availability(api)
when "include-china"
  set_china(api, true)
when "exclude-china"
  set_china(api, false)
when "submit"
  submit_for_review(api, options[:confirm])
when "withdraw"
  withdraw_submission(api)
when "sync-version"
  sync_version(api, options[:build_number])
when "remove"
  remove_listing(api, options[:locale], options[:confirm])
else
  abort "Usage: #{$PROGRAM_NAME} inspect|audit|apply|remove|rename-version|submission-metadata|update-iap-price|sync-version ..."
end
