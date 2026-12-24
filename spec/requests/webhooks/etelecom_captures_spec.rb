require 'rails_helper'

RSpec.describe 'Webhooks::Etelecom::CapturesController', type: :request do
  let(:token) { 'test-etelecom-capture-token' }
  let(:body) { { event_name: 'user_send_text', message: { text: 'xin chào' } }.to_json }
  let(:headers) { { 'CONTENT_TYPE' => 'application/json', 'X-Test-Signature' => 'abc123' } }

  before { Redis::Alfred.delete(Etelecom::WebhookCapture::REDIS_KEY) }

  it 'answers with the exact body eTelecom expects and records the request' do
    with_modified_env ETELECOM_CAPTURE_TOKEN: token do
      post "/webhooks/etelecom/capture/#{token}?source=oa", params: body, headers: headers
    end

    expect(response).to have_http_status(:ok)
    expect(response.body).to eq('ok')

    entry = Etelecom::WebhookCapture.recent(1).first
    expect(JSON.parse(entry['body'])).to eq(JSON.parse(body))
    expect(entry['headers']).to include('X-Test-Signature' => 'abc123', 'Content-Type' => 'application/json')
    expect(entry['query']).to eq('source' => 'oa')
  end

  it 'rejects a wrong token without recording anything' do
    with_modified_env ETELECOM_CAPTURE_TOKEN: token do
      post '/webhooks/etelecom/capture/wrong-token', params: body, headers: headers
    end

    expect(response).to have_http_status(:not_found)
    expect(Etelecom::WebhookCapture.recent).to be_empty
  end

  it 'is disabled when no capture token is configured' do
    with_modified_env ETELECOM_CAPTURE_TOKEN: nil do
      post "/webhooks/etelecom/capture/#{token}", params: body, headers: headers
    end

    expect(response).to have_http_status(:not_found)
  end
end
