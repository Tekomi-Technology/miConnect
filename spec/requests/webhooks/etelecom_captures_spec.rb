require 'rails_helper'

RSpec.describe 'Webhooks::Etelecom::CapturesController', type: :request do
  let(:token) { 'test-etelecom-capture-token' }
  let(:body) { { event_name: 'user_send_text', message: { text: 'xin chào' } }.to_json }
  let(:headers) { { 'CONTENT_TYPE' => 'application/json', 'X-Test-Signature' => 'abc123' } }

  before do
    ::Redis::Alfred.delete(Webhooks::Etelecom::CapturesController::REDIS_KEY)
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with('ETELECOM_CAPTURE_TOKEN', nil).and_return(token)
  end

  it 'answers with the exact body eTelecom expects and records the request' do
    post "/webhooks/etelecom/capture/#{token}?source=oa", params: body, headers: headers

    expect(response).to have_http_status(:ok)
    expect(response.body).to eq('ok')

    entry = Webhooks::Etelecom::CapturesController.recent(1).first
    expect(entry['body']).to eq(body)
    expect(entry['body_bytes']).to eq(body.bytesize)
    expect(entry['headers']).to include('X-Test-Signature' => 'abc123', 'Content-Type' => 'application/json')
    expect(entry['query']).to eq('source' => 'oa')
  end

  it 'keeps the newest capture first' do
    post "/webhooks/etelecom/capture/#{token}", params: '{"n":1}', headers: headers
    post "/webhooks/etelecom/capture/#{token}", params: '{"n":2}', headers: headers

    expect(Webhooks::Etelecom::CapturesController.recent(2).pluck('body')).to eq(['{"n":2}', '{"n":1}'])
  end

  it 'rejects a wrong token without recording anything' do
    post '/webhooks/etelecom/capture/wrong-token', params: body, headers: headers

    expect(response).to have_http_status(:not_found)
    expect(Webhooks::Etelecom::CapturesController.recent).to be_empty
  end

  it 'is disabled when no capture token is configured' do
    allow(ENV).to receive(:fetch).with('ETELECOM_CAPTURE_TOKEN', nil).and_return(nil)

    post "/webhooks/etelecom/capture/#{token}", params: body, headers: headers

    expect(response).to have_http_status(:not_found)
  end
end
