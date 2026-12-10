# frozen_string_literal: true

class ImpactOmniauthCallbacksController < DeviseTokenAuth::OmniauthCallbacksController
  def auth_hash
    @_auth_hash ||= request.env["omniauth.auth"] ||= session.delete("dta.omniauth.auth")
  end

  def get_resource_from_auth_hash
    super

    if @resource
      @resource.name = auth_hash_name
      @resource.roles = Role.where(name: azure_role_names) || []
      @resource.save!
    end

    @resource
  end

  # Only hand the auth token back to the client app (scheme and host of
  # CLIENT_URL). devise_token_auth has no redirect_whitelist configured, so
  # without this any auth_origin_url would receive the token. Returning nil
  # makes DTA render its plain error page instead of redirecting.
  protected def auth_origin_url
    url = super
    url if trusted_client_url?(url)
  end

  protected def render_data_or_redirect(message, data, user_data = {})
    # DTA's popup flow posts the token to any opener (postMessage with '*').
    # The client only uses the same-window redirect, so refuse the popup flow.
    if ["inAppBrowser", "newWindow"].include?(omniauth_window_type)
      return fallback_render("Sign-in method not supported")
    end
    return super unless auth_origin_url

    # we have overridden this to pass allow_other_host: true
    redirect_to(
      DeviseTokenAuth::Url.generate(auth_origin_url, data.merge(blank: true).merge(redirect_options)),
      allow_other_host: true
    )
  end

  private def trusted_client_url?(url)
    return false if url.blank?

    client = URI.parse(ENV["CLIENT_URL"].to_s.strip)
    target = URI.parse(url.to_s)
    client.host.present? && target.host == client.host && target.scheme == client.scheme
  rescue URI::InvalidURIError
    false
  end

  private def auth_hash_groups
    auth_hash.dig("extra", "raw_info", "groups") || []
  end

  private def auth_hash_name
    [
      auth_hash.dig("info", "first_name"),
      auth_hash.dig("info", "last_name")
    ].reject(&:blank?).join(" ").presence ||
      auth_hash.dig("info", "name").presence ||
      auth_hash.dig("info", "email")
  end

  private def azure_groups
    {
      admin: ENV["AZURE_GROUP_ADMIN"],
      contributor: ENV["AZURE_GROUP_CONTRIBUTOR"],
      manager: ENV["AZURE_GROUP_MANAGER"]
    }
  end

  private def azure_role_names
    azure_groups
      .select { |role, uuid| auth_hash_groups.include?(uuid) }
      .keys
  end
end
