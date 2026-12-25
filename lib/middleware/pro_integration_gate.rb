# OmniAuth answers POST /auth/<strategy> itself, before any controller runs, so
# a before_action cannot stop a Free user from reaching Google's consent screen.
# This sits in front of OmniAuth and only lets a signed-in Pro user start the flow.
# OmniauthCallbacksController checks the tier again when Google sends the user back.
class ProIntegrationGate
  def initialize(app)
    @app = app
  end

  def call(env)
    request = ActionDispatch::Request.new(env)
    return @app.call(env) unless start_path?(request)

    user = User.find_by(id: request.session[:user_id])
    if user.nil?
      refuse(request, "/session/new", "Please sign in")
    elsif !user.pro?
      refuse(request, "/integrations", "Integrations are a Pro feature")
    else
      @app.call(env)
    end
  end

  private

  # Matches the way OmniAuth finds its request path (OmniAuth::Strategy::Paths):
  # case-insensitive, with one trailing slash removed. Anything looser here
  # would let a request skip the gate and still start the flow.
  def start_path?(request)
    path = request.path.delete_suffix("/")
    Integration::STRATEGIES.values.any? do |strategy|
      path.casecmp?("#{request.script_name}#{OmniAuth.config.path_prefix}/#{strategy}")
    end
  end

  # No controller runs here, so the flash has to be written to the session by hand.
  def refuse(request, location, alert)
    request.flash[:alert] = alert
    request.commit_flash
    [ 302, { "location" => location, "content-type" => "text/html" }, [] ]
  end
end
