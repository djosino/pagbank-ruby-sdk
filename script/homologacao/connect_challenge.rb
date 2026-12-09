# frozen_string_literal: true

# Medição do Connect challenge (P-11). Passo a passo em docs/HOMOLOGACAO.md.
# Só emite tokens de curta duração: nenhuma escrita, nenhum certificado.
# Nunca imprime token, challenge, client_secret nem chave: só nomes, tipos,
# tamanhos, códigos de erro e impressões digitais SHA-256 truncadas.
#
#   bundle exec ruby -Ilib script/homologacao/connect_challenge.rb [sandbox|production]
#
# Variáveis: PAGBANK_SANDBOX_TOKEN (ou PAGBANK_PRODUCTION_TOKEN),
# PAGBANK_CONNECT_CLIENT_ID, PAGBANK_CONNECT_CLIENT_SECRET e
# PAGBANK_CONNECT_PRIVATE_KEY_PATH.

require 'json'
require 'net/http'
require 'openssl'
require 'uri'
require 'pagbank_sdk'

module ConnectChallenge
  module_function

  BODY = { grant_type: 'challenge', scope: 'certificate.create' }.freeze
  # Valores que não são credencial e podem ser impressos.
  SAFE_VALUES = %w[token_type expires_in scope].freeze

  def env!(name)
    value = ENV.fetch(name, '')
    abort "falta #{name}" if value.empty?
    value
  end

  def fp(value)
    OpenSSL::Digest::SHA256.hexdigest(value.to_s)[0, 12]
  end

  def post_token(base_url, token, client_id, client_secret)
    uri = URI("#{base_url}#{PagBankSDK::Transport::TOKEN_ENDPOINT}")
    req = Net::HTTP::Post.new(uri)
    req['Authorization'] = "Bearer #{token}"
    req['Content-Type'] = 'application/json'
    req['Accept'] = 'application/json'
    req['X_CLIENT_ID'] = client_id
    req['X_CLIENT_SECRET'] = client_secret
    req.body = JSON.generate(BODY)
    Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5,
      read_timeout: 15) { |http| http.request(req) }
  end

  def describe_fields(body)
    puts 'campos:'
    body.each do |name, value|
      desc = value.class.to_s
      desc += ", #{value.bytesize} bytes" if value.is_a?(String)
      desc += ", valor #{value.inspect}" if SAFE_VALUES.include?(name)
      puts "  #{name}: #{desc}"
    end
  end

  def describe_challenge(challenge, key)
    begin
      bytes = challenge.gsub(/\s/, '').unpack1('m0')
      puts "challenge: base64 estrito ok, #{bytes.bytesize} bytes cifrados " \
           "(esperado #{key.n.num_bytes})"
    rescue ArgumentError
      puts 'challenge: NÃO é base64 estrito'
    end
    plain = PagBankSDK::Connect.decrypt(challenge, key)
    printable = plain.encoding == Encoding::UTF_8 && plain.match?(/\A[[:print:]]*\z/)
    puts "decifração OAEP SHA-256: ok, #{plain.bytesize} bytes, " \
         "encoding #{plain.encoding}, imprimível #{printable}, " \
         "ascii #{plain.ascii_only?}, sha256 #{fp(plain)}"
  rescue PagBankSDK::Error => e
    puts "decifração OAEP SHA-256: FALHOU (#{e.message})"
  end

  # Corpo de erro: só códigos e descrições do PagBank, sem dado da conta.
  def raw_call(base_url, token, client_id, client_secret, key)
    puts "\n== 1. POST /oauth2/token cru"
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    res = post_token(base_url, token, client_id, client_secret)
    elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
    puts "status #{res.code} em #{elapsed.round(2)} s"
    puts "headers: #{res.to_hash.keys.sort.join(', ')}"
    puts "content-type: #{res['content-type']}"
    body = JSON.parse(res.body.to_s)
    unless res.code == '200' && body.is_a?(Hash)
      puts "erro: #{JSON.generate(body.is_a?(Hash) ? body['error_messages'] : body)}"
      return
    end
    describe_fields(body)
    describe_challenge(body['challenge'].to_s, key)
    puts "access_token sha256 #{fp(body['access_token'])}"
    body['access_token']
  rescue JSON::ParserError
    puts "corpo não JSON, #{res.body.to_s.bytesize} bytes"
  end

  def gem_call(label, connect, raw_token)
    puts "\n== #{label}"
    result = connect.challenge
    puts "ok: #{result.inspect}"
    puts "  access_token #{result.access_token.bytesize} bytes, sha256 " \
         "#{fp(result.access_token)}, igual ao da chamada crua: " \
         "#{raw_token ? result.access_token == raw_token : 'sem chamada crua'}"
    puts "  challenge decifrado #{result.challenge.bytesize} bytes, sha256 " \
         "#{fp(result.challenge)}"
  rescue PagBankSDK::Error => e
    puts "#{e.class} status=#{e.status.inspect} #{e.message}"
    codes = Array(e.errors).map do |err|
      err.is_a?(Hash) ? err.slice('code', 'description', 'parameter_name') : err.to_s
    end
    puts "  errors: #{JSON.generate(codes)}" unless codes.empty?
  end

  def run(environment)
    env = environment.to_sym
    abort 'ambiente: sandbox ou production' unless PagBankSDK::Connect::HOSTS.key?(env)
    token = env!(env == :sandbox ? 'PAGBANK_SANDBOX_TOKEN' : 'PAGBANK_PRODUCTION_TOKEN')
    client_id = env!('PAGBANK_CONNECT_CLIENT_ID')
    client_secret = env!('PAGBANK_CONNECT_CLIENT_SECRET')
    key = PagBankSDK::Connect.private_key(
      File.read(env!('PAGBANK_CONNECT_PRIVATE_KEY_PATH')),
    )
    puts "== #{env}: chave RSA #{key.n.num_bits} bits, SPKI sha256 " \
         "#{fp(key.public_key.to_der)} (a mesma do check da URL cadastrada)"

    raw_token = raw_call(PagBankSDK::Connect::HOSTS[env], token, client_id,
      client_secret, key)
    { '2. Connect#challenge com client_id/secret' => { client_id:, client_secret: },
      '3. Connect#challenge sem X_CLIENT_*' => {} }.each do |label, extra|
      connect = PagBankSDK::Connect.new(token:, private_key: key, environment: env,
        **extra)
      gem_call(label, connect, raw_token)
    end
  end
end

ConnectChallenge.run(ARGV.shift || 'sandbox')
