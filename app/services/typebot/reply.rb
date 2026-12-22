# What Typebot answered to a chat request: the bubbles to show, what it waits for next, and whether the flow
# asked to hand the conversation over.
class Typebot::Reply
  # Typebot rewrites a redirect without a web address to `https://chatwoot://handoff`, so both spellings count.
  ACTION_URL = %r{\A(?:https?://)?chatwoot://(handoff|resolve)\z}

  attr_reader :session_id

  def initialize(body, session_id:)
    @body = body
    @session_id = session_id
  end

  # Text bubbles keep their text; image, audio, video and embed bubbles are sent as their link.
  def texts
    Array(@body['messages']).filter_map do |bubble|
      content = bubble['content'] || {}
      content['markdown'].presence || content['url'].presence
    end
  end

  def choices
    input = @body['input'] || {}
    return [] unless input['type'] == 'choice input'

    Array(input['items']).pluck('content')
  end

  def action
    redirect_urls = Array(@body['clientSideActions']).filter_map { |action| action.dig('redirect', 'url') if action['type'] == 'redirect' }
    redirect_urls.filter_map { |url| url.match(ACTION_URL)&.captures&.first&.to_sym }.first
  end

  # A flow that waits for no further answer is over, and so is one that handed the conversation over.
  def finished?
    @body['input'].blank? || action.present?
  end
end
