require "socket"

class DemoController < ApplicationController
  SITE = JSON.parse(File.read(Rails.root.join("site.json"))).freeze

  before_action { @site = SITE }

  def home
    @tab = :home
    @runtime = "Ruby #{RUBY_VERSION} · Rails #{Rails.version}"
  end

  def performance
    @tab = :performance
    @status = collect
  end

  def resources
    @tab = :resources
  end

  def status
    render json: collect
  end

  def accent
    return head(:no_content) unless database?

    began = clock
    @minutes = Visit.per_minute_last_hour.count
    @query_ms = ms(began)
    @sql = Visit.per_minute_last_hour.select(Arel.sql("count(*)")).to_sql
    @rendered_at = Time.current
  end

  private

  def collect
    began = clock
    errors = []

    visits, db_ms = database? ? attempt("db", errors, [ nil, nil ]) { record_visit } : [ nil, nil ]
    cache_ms = cache? ? attempt("cache", errors, nil) { round_trip } : nil

    status = {
      app: SITE["repo"],
      framework: "Rails",
      framework_version: Rails.version,
      language: "ruby",
      runtime_version: RUBY_VERSION,
      environment: ENV.fetch("LARAVEL_CLOUD_ENV_NAME", "local"),
      commit: ENV.fetch("LARAVEL_CLOUD_COMMIT_SHA", "local")[0, 7],
      instance: Socket.gethostname,
      uptime_s: uptime,
      memory_rss_mb: rss_mb,
      database: database? ? "attached" : "not attached",
      cache: cache? ? "attached" : "not attached",
      timings_ms: { request: nil, db: db_ms, cache: cache_ms },
      visits: visits
    }
    status[:errors] = errors if errors.any?
    status[:timings_ms][:request] = ms(began)
    status
  end

  def database? = ENV["DATABASE_URL"].present?
  def cache? = ENV["REDIS_URL"].present?

  def record_visit
    began = clock
    Visit.create!
    [ Visit.count, ms(began) ]
  end

  def round_trip
    began = clock
    key = "#{ENV.fetch("DEMO_KEY_PREFIX", "rails:")}ping"
    redis.set(key, Process.clock_gettime(Process::CLOCK_REALTIME, :nanosecond), ex: 60)
    redis.get(key)
    ms(began)
  end

  def redis
    @@redis ||= Redis.new(url: ENV.fetch("REDIS_URL"))
  end

  def attempt(what, errors, fallback)
    yield
  rescue StandardError => e
    errors << "#{what}: #{e.message}"
    fallback
  end

  def uptime
    [ (Time.now - File.stat("/proc/self").mtime).to_i, 0 ].max
  rescue SystemCallError
    0
  end

  def rss_mb
    pages = File.read("/proc/self/statm").split[1].to_i
    (pages * 4096 / 1048576.0).round(2)
  rescue SystemCallError
    0.0
  end

  def clock = Process.clock_gettime(Process::CLOCK_MONOTONIC)

  def ms(began) = ((clock - began) * 1000).round(2)
end
