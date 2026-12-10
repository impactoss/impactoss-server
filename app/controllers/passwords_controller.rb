# frozen_string_literal: true

# Ported from sg-dev (redirect check only). Rails blocks redirects to other
# hosts, so the reset link's redirect to the client app fails without this.
# Only the host in CLIENT_URL (and localhost) is allowed as redirect target.
class PasswordsController < DeviseTokenAuth::PasswordsController
  def redirect_options
    trusted_host = URI.parse(ENV["CLIENT_URL"].to_s.strip).host
    redirect_host = begin
      URI.parse(params[:redirect_url]).host
    rescue
      nil
    end

    allowed_hosts = [trusted_host, "localhost", "127.0.0.1"]

    if allowed_hosts.include?(redirect_host)
      {allow_other_host: true}
    else
      raise ActionController::BadRequest.new("Unsafe redirect_url: #{params[:redirect_url]}")
    end
  end
end
