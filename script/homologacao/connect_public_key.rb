# frozen_string_literal: true

# Endpoint da chave pública do Connect, no formato do guia
# https://developer.pagbank.com.br/docs/connect-challenge: GET, Content-Type
# application/json, {"public_key": "<chave pública .pem>", "created_at": <long>}.
# Passo a passo em docs/HOMOLOGACAO.md.
#
# Lê a chave privada de PAGBANK_CONNECT_PRIVATE_KEY_PATH e publica só a pública
# derivada. Nunca imprime a chave privada.
#
#   bundle exec ruby -Ilib script/homologacao/connect_public_key.rb serve \
#     [--port 8787] [--path /connect/public-key] [--format pem|base64]
#   bundle exec ruby -Ilib script/homologacao/connect_public_key.rb write \
#     [--out connect-public-key.json] [--format pem|base64]
#   bundle exec ruby -Ilib script/homologacao/connect_public_key.rb check URL
#
# --format pem (padrão): PEM com cabeçalhos, como o exemplo Node do guia; foi o que
# se cadastrou no sandbox em 2026-12-09. --format base64: só o base64 do SPKI, como
# o exemplo Java; usar se o PagBank responder 41015 ou 41016 com o PEM.

require 'json'
require 'net/http'
require 'openssl'
require 'optparse'
require 'socket'
require 'time'
require 'uri'
require 'pagbank_sdk'

module ConnectPublicKey
  module_function

  def fingerprint(pkey)
    OpenSSL::Digest::SHA256.hexdigest(pkey.public_key.to_der)[0, 12]
  end

  def local_key
    path = ENV.fetch('PAGBANK_CONNECT_PRIVATE_KEY_PATH', '')
    abort 'falta PAGBANK_CONNECT_PRIVATE_KEY_PATH' if path.empty?
    # Mesma validação da gem: RSA, privada, sem senha, >= 2048 bits.
    [PagBankSDK::Connect.private_key(File.read(path)), File.mtime(path)]
  end

  # created_at: data em que a chave foi gerada, timestamp long em ms (exemplo
  # 1580237849044 do guia). Usa o mtime do arquivo da chave.
  def created_ms(created)
    (created.to_f * 1000).to_i
  end

  def document(key, created, format)
    public_key =
      if format == 'pem'
        PagBankSDK::Connect.public_key_for(key)
      else
        [key.public_key.to_der].pack('m0')
      end
    JSON.generate(public_key:, created_at: created_ms(created))
  end

  def summary(key, created, format)
    "RSA #{key.n.num_bits} bits, SPKI sha256 #{fingerprint(key)}, formato #{format}, " \
      "created_at #{created_ms(created)} (#{created.utc.iso8601})"
  end

  def respond(client, status, body, head)
    client.write "HTTP/1.1 #{status}\r\n" \
                 "Content-Type: application/json\r\n" \
                 "Content-Length: #{body.bytesize}\r\n" \
                 "Cache-Control: no-store\r\n" \
                 "Connection: close\r\n\r\n"
    client.write body unless head
  end

  def read_request(client)
    client.timeout = 5
    method, target = client.gets.to_s.chomp.split(' ', 3)
    headers = {}
    while (line = client.gets) && !line.strip.empty?
      name, value = line.split(':', 2)
      headers[name.strip.downcase] = value.to_s.strip
    end
    [method, target, headers]
  end

  # O log de cada acesso mostra quando e como o PagBank busca a chave.
  def handle(client, body, expected_path)
    method, target, headers = read_request(client)
    return if method.nil? # conexão sem requisição (sonda de porta)

    ok = %w[GET HEAD].include?(method) && target.to_s.split('?', 2).first == expected_path
    status = ok ? '200 OK' : '404 Not Found'
    respond(client, status, ok ? body : '{"error":"not_found"}', method == 'HEAD')
    puts "[#{Time.now.utc.iso8601(3)}] #{method} #{target} -> #{status[0, 3]} " \
         "| xff=#{headers['x-forwarded-for'] || '-'} " \
         "| ua=#{headers['user-agent'].to_s[0, 100].inspect} " \
         "| accept=#{headers['accept'].to_s[0, 60].inspect}"
  rescue IO::TimeoutError, Errno::ECONNRESET, Errno::EPIPE => e
    puts "[#{Time.now.utc.iso8601(3)}] conexão abortada (#{e.class})"
  end

  def serve(opts)
    key, created = local_key
    body = document(key, created, opts[:format])
    server = TCPServer.new('127.0.0.1', opts[:port])
    $stdout.sync = true
    puts "chave: #{summary(key, created, opts[:format])}"
    puts "servindo http://127.0.0.1:#{opts[:port]}#{opts[:path]} (Ctrl-C para sair)"
    trap('INT') { exit }
    loop do
      Thread.new(server.accept) do |client|
        handle(client, body, opts[:path])
      ensure
        client.close
      end
    end
  end

  def write(opts)
    key, created = local_key
    File.write(opts[:out], document(key, created, opts[:format]))
    puts "gravado #{opts[:out]}: #{summary(key, created, opts[:format])}"
  end

  # User-Agent de cliente de API e sem cabeçalho de bypass: o ngrok gratuito mostra
  # página de aviso a navegadores, e a checagem deve ver o que o PagBank veria.
  def fetch(url)
    uri = URI(url)
    Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https',
      open_timeout: 5, read_timeout: 10) do |http|
      http.get(uri.request_uri, 'User-Agent' => 'connect-public-key-check',
        'Accept' => 'application/json')
    end
  end

  def served_key(public_key)
    return OpenSSL::PKey.read(public_key) if public_key.include?('BEGIN')

    OpenSSL::PKey.read(public_key.gsub(/\s/, '').unpack1('m0'))
  end

  def check(url)
    key, = local_key
    res = fetch(url)
    puts "status #{res.code}, content-type #{res['content-type'].inspect}"
    abort 'FALHA: status diferente de 200' unless res.code == '200'
    unless res['content-type'].to_s.start_with?('application/json')
      abort 'FALHA: content-type não é application/json'
    end
    doc = JSON.parse(res.body)
    puts "campos: #{doc.keys.join(', ')}"
    abort 'FALHA: created_at não é inteiro' unless doc['created_at'].is_a?(Integer)
    public_key = doc['public_key'].to_s
    served = served_key(public_key)
    puts "formato servido: #{public_key.include?('BEGIN') ? 'pem' : 'base64'}, " \
         "#{served.n.num_bits} bits, SPKI sha256 #{fingerprint(served)}"
    unless fingerprint(served) == fingerprint(key)
      abort "FALHA: a chave servida não é a do par local (#{fingerprint(key)})"
    end
    puts 'OK: a URL serve a chave pública do par local'
  end
end

opts = { port: 8787, path: '/connect/public-key', format: 'pem',
         out: 'connect-public-key.json' }
mode = ARGV.shift
OptionParser.new do |o|
  o.on('--port N', Integer) { |v| opts[:port] = v }
  o.on('--path P') { |v| opts[:path] = v.start_with?('/') ? v : "/#{v}" }
  o.on('--format F', %w[pem base64]) { |v| opts[:format] = v }
  o.on('--out FILE') { |v| opts[:out] = v }
end.parse!(ARGV)

case mode
when 'serve' then ConnectPublicKey.serve(opts)
when 'write' then ConnectPublicKey.write(opts)
when 'check' then ConnectPublicKey.check(ARGV.shift || abort('uso: check URL'))
else abort 'uso: serve | write | check URL (veja o cabeçalho do script)'
end
