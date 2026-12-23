require 'rails_helper'

RSpec.describe Typebot::Reply do
  def reply(body)
    described_class.new(body, session_id: 'session-1')
  end

  describe '#texts' do
    it 'keeps text and sends media as its link' do
      body = { 'messages' => [
        { 'type' => 'text', 'content' => { 'type' => 'markdown', 'markdown' => 'Hello **Ana**' } },
        { 'type' => 'image', 'content' => { 'url' => 'https://example.com/logo.png' } },
        { 'type' => 'audio', 'content' => { 'url' => 'https://example.com/hi.mp3' } }
      ] }

      expect(reply(body).texts).to eq(['Hello **Ana**', 'https://example.com/logo.png', 'https://example.com/hi.mp3'])
    end

    it 'is empty when there are no bubbles' do
      expect(reply({}).texts).to eq([])
    end
  end

  describe '#choices' do
    it 'lists the options of a choice input' do
      body = { 'input' => { 'type' => 'choice input', 'items' => [{ 'content' => 'Sales' }, { 'content' => 'Support' }] } }

      expect(reply(body).choices).to eq(%w[Sales Support])
    end

    it 'is empty for any other input' do
      expect(reply('input' => { 'type' => 'text input' }).choices).to eq([])
    end
  end

  describe '#action' do
    def redirect(url)
      { 'clientSideActions' => [{ 'type' => 'redirect', 'redirect' => { 'url' => url } }] }
    end

    it 'reads the hand-over links, also the way Typebot rewrites them' do
      expect(reply(redirect('chatwoot://handoff')).action).to eq(:handoff)
      expect(reply(redirect('https://chatwoot://handoff')).action).to eq(:handoff)
      expect(reply(redirect('https://chatwoot://resolve')).action).to eq(:resolve)
    end

    it 'ignores every other redirect and action' do
      expect(reply(redirect('https://example.com')).action).to be_nil
      expect(reply('clientSideActions' => [{ 'type' => 'wait', 'wait' => { 'secondsToWaitFor' => 1 } }]).action).to be_nil
    end
  end

  describe '#finished?' do
    it 'is false while the flow waits for an answer' do
      expect(reply('input' => { 'type' => 'text input' })).not_to be_finished
    end

    it 'is true when the flow waits for nothing' do
      expect(reply('messages' => [])).to be_finished
    end

    it 'is true when the flow handed the conversation over, even with an input left' do
      body = { 'input' => { 'type' => 'text input' },
               'clientSideActions' => [{ 'type' => 'redirect', 'redirect' => { 'url' => 'https://chatwoot://handoff' } }] }

      expect(reply(body)).to be_finished
    end
  end
end
