# Saves the real app as a static, click-through demo for GitHub Pages.
#
#   DATABASE_URL=sqlite3:tmp/demo.sqlite3 bin/rails db:prepare db:seed
#   DATABASE_URL=sqlite3:tmp/demo.sqlite3 bundle exec ruby script/build_demo.rb
#
# It signs in as each demo account, follows every link, and saves what the app
# answers. For Pat it also confirms a request and places the simulated call, so
# the "before", "calling" and "done" pages are the app's own.
require_relative "../config/environment"
require "nokogiri"
require "action_dispatch/testing/integration"

abort "Use a throwaway database: set DATABASE_URL" unless ENV["DATABASE_URL"].to_s.include?("tmp/")

OUT = Rails.root.join("_site")
TASK = "Cancel my Streamly Premium plan"
DETAILS = { interpreted_task: "Cancel the Premium plan and confirm the last billing date",
            provider_name: "Streamly", subscription_details: "Account pat@example.com" }.freeze
FileUtils.mkdir_p(OUT.join("assets"))
ActiveJob::Base.queue_adapter = :test # the call is placed by hand below

class Recorder
  MAX_PAGES = 200

  def initialize(session, folder)
    @session, @folder, @files, @queue = session, folder, {}, []
  end

  # Saves every page that can be reached by links from the given paths.
  def crawl(*paths, &edit)
    paths.each { |path| file_for(path) }
    while (path = @queue.shift)
      raise "Too many pages under #{@folder}" if @files.size > MAX_PAGES

      page = fetch(path) || next
      clean(page)
      link(page, @files.fetch(path))
      edit&.call(page, path)
      save(@files.fetch(path), page.to_html)
    end
    self
  end

  private

  def fetch(path)
    @session.get(path)
    raise "#{path} answered #{@session.response.status}" unless @session.response.status == 200

    Nokogiri::HTML5(@session.response.body)
  end

  # Redirects are followed here, so a link always points at a page that exists.
  def file_for(path)
    @files[path] ||= begin
      @session.get(path)
      if @session.response.redirect?
        target = URI(@session.response.location)
        target.host == @session.host ? file_for(target.request_uri) : nil
      elsif @session.response.status == 200 && @session.response.media_type == "text/html"
        @queue << path
        name = path.delete_prefix("/").gsub(/[^\w\/]+/, "-").presence || "index"
        "#{@folder}/#{name}.html"
      end
    end
  end

  def clean(page)
    page.css("meta[name^=csrf], meta[name=csp-nonce], meta[http-equiv=refresh], input[name=authenticity_token], script").remove
    page.xpath("//comment()").remove
  end

  def link(page, file)
    up = "../" * file.count("/")
    page.css("link[rel=stylesheet]").each { |tag| tag["href"] = up + save_asset(tag["href"]) }
    page.css("link[rel*=icon]").each { |tag| tag["href"] = "#{up}assets#{tag["href"]}" }
    page.css("a[href^='/']").each do |tag|
      target = file_for(tag["href"])
      target ? tag["href"] = up + target : tag["data-demo-off"] = ""
    end
    page.css("form").each do |form|
      form["data-demo-next"] = "#{up}index.html" if form["action"] == "/session"
      form.remove_attribute("action")
    end
    page.at_css("body")["data-demo-home"] = "#{up}index.html"
    page.at_css("head") << %(<link rel="stylesheet" href="#{up}assets/demo.css"><script type="module" src="#{up}assets/demo.js"></script>)
  end

  def save_asset(path)
    name = "assets/#{File.basename(path)}"
    @session.get(path)
    raise "#{path} answered #{@session.response.status}" unless @session.response.status == 200

    OUT.join(name).binwrite(@session.response.body)
    name
  end

  def save(file, html)
    OUT.join(file).tap { |target| FileUtils.mkdir_p(target.dirname) }.write(html)
  end
end

def sign_in(name)
  ActionDispatch::Integration::Session.new(Rails.application).tap do |session|
    session.host! "localhost"
    session.post "/session", params: { email: "#{name}@example.com", password: "demo-password" }
    session.get "/"
    raise "Could not sign in as #{name}" unless session.response.body.include?("#{name}@example.com")
  end
end

ActionController::Base.allow_forgery_protection = false

# Runs a block once the call is open, then talks without pauses.
class PausedProvider < CallProviders::Simulated
  def initialize(&while_calling)
    super(line_delay: 0)
    @while_calling = while_calling
  end

  def converse(call)
    @while_calling.call(call)
    super
  end
end

%w[fay eli ada].each { |name| Recorder.new(sign_in(name), name).crawl("/") }

pat = sign_in("pat")
request = User.find_by!(email: "pat@example.com").call_requests.find_by!(task_description: TASK)
abort "#{TASK} was already confirmed: start from a new database" if request.confirmed_at?

request_path = "/call_requests/#{request.id}"
request_file = "#{request_path.delete_prefix("/")}.html"
Recorder.new(pat, "pat").crawl("/", request_path) do |page, path|
  next unless path == request_path

  form = page.at_css("form:has(textarea)")
  form["data-demo-next"] = "../../pat-calling/#{request_file}"
  DETAILS.each do |field, value|
    input = form.at_css("[name='call_request[#{field}]']")
    input["readonly"] = ""
    input.name == "textarea" ? input.content = value : input["value"] = value
  end
end

pat.patch "#{request_path}/confirm", params: { call_request: DETAILS }
raise "Confirm answered #{pat.response.status}" unless pat.response.redirect?
pat.follow_redirect! # shows the one-time notice here, so it is not on a random page

live_file = nil
CallAgent.start(request.reload, provider: PausedProvider.new { |call|
  live_path = "/calls/#{call.id}/live_transcript"
  live_file = OUT.join("pat-calling/#{live_path.delete_prefix("/")}.html")
  Recorder.new(pat, "pat-calling").crawl(request_path, live_path)
})
raise "The simulated call did not complete" unless request.reload.status == "completed"
Call.where(call_request: request.user.call_requests).ids.each { |id| PublishCallUpdateJob.perform_now(id) }

# The page that streamed these lines over Action Cable now replays them.
lines = Transcript.find_by!(call_id: request.calls.last.id).timestamped_segments.map { |line| line.slice("speaker_label", "text") }
live = Nokogiri::HTML5(live_file.read)
feed = live.at_css("[data-live-transcript]")
feed["data-demo-lines"] = lines.to_json
feed["data-demo-next"] = "../../../pat-done/#{request_file}"
live_file.write(live.to_html)

Recorder.new(pat, "pat-done").crawl(request_path, "/")

FileUtils.cp(%w[icon.png icon.svg].map { |icon| Rails.public_path.join(icon) }, OUT.join("assets"))
FileUtils.cp(%w[demo.css demo.js].map { |file| Rails.root.join("script/demo", file) }, OUT.join("assets"))
start = ERB.new(Rails.root.join("script/demo/index.html.erb").read)
stylesheet = OUT.glob("assets/application*.css").first.basename
OUT.join("index.html").write(start.result_with_hash(request_file: request_file, stylesheet: stylesheet))
puts "Saved #{OUT.glob("**/*.html").size} pages in #{OUT}"
