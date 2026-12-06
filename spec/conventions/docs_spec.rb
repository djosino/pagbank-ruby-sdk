# frozen_string_literal: true

# Documentation rules.
# Rules return violation messages so they run on real docs and on the broken
# ones in spec/fixtures/docs_invalid.
module DocsRules
  LINK = /\[[^\]]*\]\(([^)\s]+)(?:\s+"[^"]*")?\)/
  REPO_PATH = %r{`((?:lib|spec|docs|bin|\.github|\.claude|\.githooks)/[^`\s*<>{}]+)`}
  SKILL_REF = %r{`/([a-z][a-z0-9-]*)`}
  RULE_PARTS = ['Por quê', 'Como aplicar', 'Como verificar'].freeze
  EXTERNAL = %r{\A(?:[a-z][a-z0-9+.-]*:|#|//)}i

  module_function

  def prose_lines(path)
    in_fence = false
    File.readlines(path, chomp: true).filter_map do |line|
      in_fence = !in_fence if line.lstrip.start_with?('```')
      line unless in_fence || line.lstrip.start_with?('```')
    end
  end

  def link_violations(path)
    prose_lines(path).flat_map { |line| line.scan(LINK).flatten }.filter_map do |target|
      next if target.match?(EXTERNAL)

      file = target.split('#').first
      next if file.empty? || File.exist?(File.expand_path(file, File.dirname(path)))

      "#{File.basename(path)}: broken link #{target}"
    end
  end

  def map_violations(path)
    text = prose_lines(path).join("\n")
    missing_paths = text.scan(REPO_PATH).flatten.uniq.reject do |cited|
      File.exist?(RepoRoot.join(cited))
    end

    file = File.basename(path)
    [
      *missing_paths.map { |cited| "#{file}: path does not exist #{cited}" },
      *missing_skills(text).map { |name| "#{file}: skill does not exist #{name}" },
    ]
  end

  def missing_skills(text)
    text.scan(SKILL_REF).flatten.uniq.reject do |name|
      File.exist?(RepoRoot.join('.claude/skills', name, 'SKILL.md'))
    end
  end

  def rule_violations(path)
    sections = File.read(path).split(/^### /)[1..] || []
    return ["#{File.basename(path)}: no rules found"] if sections.empty?

    sections.flat_map do |section|
      title = section.lines.first.strip
      RULE_PARTS.reject { |part| section.match?(/^(- )?\*\*#{part}\*\*:/) }
                .map { |part| "#{File.basename(path)}: rule '#{title}' missing #{part}" }
    end
  end

  # Wording that ties the docs to one application using the gem. Narrow on
  # purpose: "GitHub App" or `app_id` must still pass.
  SPECIFIC_CONSUMER = /
    \bapps?\s+(?:consumidor|atual)
    | \b(?:o|do|no|ao|pelo|num|um)\s+apps?\b
    | \baplicaç(?:ão|ões)\s+consumidoras?
  /xi

  # Whole file, code fences included: the agent prompts live in fences.
  def consumer_violations(path)
    File.readlines(path, chomp: true).each_with_index.filter_map do |line, index|
      next unless line.match?(SPECIFIC_CONSUMER)

      "#{File.basename(path)}:#{index + 1}: names a specific consumer: #{line.strip}"
    end
  end
end

RSpec.describe 'Documentation conventions' do
  def invalid_doc(name)
    RepoRoot.fixture('docs_invalid', name)
  end

  describe 'relative links' do
    root_docs = %w[README CHANGELOG CONTRIBUTING SECURITY AGENTS CLAUDE]
    documents = Dir[
      RepoRoot.join("{#{root_docs.join(',')}}.md"),
      RepoRoot.join('docs/**/*.md'),
    ]

    documents.each do |path|
      it "#{path.delete_prefix("#{RepoRoot::PATH}/")} has no broken relative link" do
        expect(DocsRules.link_violations(path)).to be_empty
      end
    end

    it 'flags a broken link outside code fences' do
      violations = DocsRules.link_violations(invalid_doc('broken_link.md'))

      expect(violations).to eq(['broken_link.md: broken link does-not-exist.md'])
    end
  end

  describe 'AGENTS.md map and skills' do
    it 'cites only real paths and skills' do
      skip 'AGENTS.md not created yet' unless File.exist?(RepoRoot.join('AGENTS.md'))

      expect(DocsRules.map_violations(RepoRoot.join('AGENTS.md'))).to be_empty
    end

    it 'flags missing paths and skills' do
      violations = DocsRules.map_violations(invalid_doc('agents_bad_map.md'))

      expect(violations).to contain_exactly(
        'agents_bad_map.md: path does not exist lib/pagbank_sdk/nope.rb',
        'agents_bad_map.md: skill does not exist skill-that-does-not-exist',
      )
    end
  end

  describe 'docs/rules format' do
    Dir[RepoRoot.join('docs/rules/*.md')].each do |path|
      it "#{File.basename(path)} gives every rule why, how to apply and how to verify" do
        expect(DocsRules.rule_violations(path)).to be_empty
      end
    end

    it 'flags a rule without how to verify' do
      violations = DocsRules.rule_violations(invalid_doc('rule_missing_verify.md'))

      expect(violations).to eq(
        ["rule_missing_verify.md: rule 'Registre sempre o motivo' " \
         'missing Como verificar'],
      )
    end

    it 'accepts a complete rule' do
      violations = DocsRules.rule_violations(invalid_doc('rule_complete.md'))

      expect(violations).to be_empty
    end
  end

  describe 'consumer-neutral wording' do
    documents = Dir[
      RepoRoot.join('*.md'),
      RepoRoot.join('docs/**/*.md'),
      RepoRoot.join('.github/pull_request_template.md'),
    ]

    documents.each do |path|
      it "#{path.delete_prefix("#{RepoRoot::PATH}/")} names no specific consumer" do
        expect(DocsRules.consumer_violations(path)).to be_empty
      end
    end

    it 'flags a specific consumer in and out of fences, sparing neutral wording' do
      violations = DocsRules.consumer_violations(invalid_doc('specific_consumer.md'))

      lines = violations.map { |violation| violation.split(':')[1] }

      expect(lines).to eq(%w[3 6 9])
    end
  end
end
