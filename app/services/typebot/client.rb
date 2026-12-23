# Talks to Typebot: the builder API (with the token the Super Admin saved in Settings > Typebot) to list and look up
# flows, and the viewer chat API to run them.
class Typebot::Client
  class Error < StandardError; end
  # Nothing reached Typebot, so the same request is safe to send again.
  class ConnectionError < Error; end
  class SessionNotFound < Error; end

  BUILDER_TIMEOUT = 10
  # A flow may call slow external services before it answers.
  CHAT_TIMEOUT = 30
  JSON_HEADERS = { 'Content-Type' => 'application/json' }.freeze

  # Published flows across the workspaces the token can see, as [name, typebot id] pairs.
  def published_flows
    flows = workspace_ids.flat_map { |workspace_id| builder_get('/api/v1/typebots', workspaceId: workspace_id).fetch('typebots') }
    flows.select { |flow| flow['publishedTypebotId'].present? }.map { |flow| [flow['name'], flow['id']] }
  end

  # The chat API only knows a flow by its public id, which the flow list does not include.
  def public_id(typebot_id)
    builder_get("/api/v1/typebots/#{typebot_id}").dig('typebot', 'publicId').presence ||
      raise(Error, "Typebot flow #{typebot_id} has no public id")
  end

  def start_chat(public_id, prefilled_variables)
    body = chat_post("/api/v1/typebots/#{public_id}/startChat", prefilledVariables: prefilled_variables)
    Typebot::Reply.new(body, session_id: body.fetch('sessionId'))
  end

  def continue_chat(session_id, message)
    body = chat_post("/api/v1/sessions/#{session_id}/continueChat", message: message)
    Typebot::Reply.new(body, session_id: session_id)
  end

  private

  def workspace_ids
    builder_get('/api/v1/workspaces').fetch('workspaces').pluck('id')
  end

  def builder_get(path, query = {})
    perform(path) do
      HTTParty.get("#{base_url('TYPEBOT_BUILDER_API_URL')}#{path}", query: query, headers: { 'Authorization' => "Bearer #{api_token}" },
                                                                    timeout: BUILDER_TIMEOUT)
    end
  end

  def chat_post(path, payload)
    perform(path) do
      HTTParty.post("#{base_url('TYPEBOT_VIEWER_API_URL')}#{path}", headers: JSON_HEADERS, timeout: CHAT_TIMEOUT,
                                                                    body: payload.merge(textBubbleContentFormat: 'markdown').to_json)
    end
  end

  def perform(path)
    response = yield
    return response.parsed_response if response.success?
    raise SessionNotFound, 'Typebot session not found' if response.code == 404 && path.start_with?('/api/v1/sessions/')

    raise Error, "Typebot answered #{response.code} for #{path}"
  rescue Errno::ECONNREFUSED, SocketError, Net::OpenTimeout => e
    raise ConnectionError, "Typebot could not be reached: #{e.message}"
  rescue HTTParty::Error, SystemCallError, Net::ReadTimeout => e
    raise Error, "Typebot request failed: #{e.message}"
  end

  def base_url(config_name)
    GlobalConfig.get_value(config_name).to_s.chomp('/').presence || raise(Error, "#{config_name} is not configured")
  end

  def api_token
    GlobalConfig.get_value('TYPEBOT_API_TOKEN').presence || raise(Error, 'Typebot API token is not configured')
  end
end
