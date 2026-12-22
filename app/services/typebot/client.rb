# Talks to the Typebot builder API with the token the Super Admin saved in Settings > Typebot.
class Typebot::Client
  class Error < StandardError; end

  REQUEST_TIMEOUT = 10

  # Published flows across the workspaces the token can see, as [name, typebot id] pairs.
  def published_flows
    flows = workspace_ids.flat_map { |workspace_id| get('/api/v1/typebots', workspaceId: workspace_id).fetch('typebots') }
    flows.select { |flow| flow['publishedTypebotId'].present? }.map { |flow| [flow['name'], flow['id']] }
  end

  private

  def workspace_ids
    get('/api/v1/workspaces').fetch('workspaces').pluck('id')
  end

  def get(path, query = {})
    response = HTTParty.get("#{builder_api_url}#{path}", query: query, headers: { 'Authorization' => "Bearer #{api_token}" },
                                                         timeout: REQUEST_TIMEOUT)
    raise Error, "Typebot answered #{response.code} for #{path}" unless response.success?

    response.parsed_response
  rescue HTTParty::Error, SocketError, SystemCallError, Net::OpenTimeout, Net::ReadTimeout => e
    raise Error, "Typebot could not be reached: #{e.message}"
  end

  def builder_api_url
    GlobalConfig.get_value('TYPEBOT_BUILDER_API_URL').to_s.chomp('/').presence || raise(Error, 'Typebot Builder API URL is not configured')
  end

  def api_token
    GlobalConfig.get_value('TYPEBOT_API_TOKEN').presence || raise(Error, 'Typebot API token is not configured')
  end
end
