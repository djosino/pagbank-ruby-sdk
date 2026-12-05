# frozen_string_literal: true

# Absolute path of the repository root, shared by the convention specs.
module RepoRoot
  PATH = File.expand_path('../..', __dir__)

  def self.join(*parts)
    File.join(PATH, *parts)
  end

  def self.fixture(*parts)
    join('spec/fixtures', *parts)
  end
end
