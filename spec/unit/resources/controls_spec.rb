# frozen_string_literal: true

require 'spec_helper'

describe 'Go tooling controls' do
  step_into :golang, :golang_package
  platform 'ubuntu', '24.04'

  context 'with custom archives' do
    recipe do
      golang 'go' do
        url 'https://example.org/bootstrap.tar.gz?build=1'
        source_url 'https://example.org/custom.tar.gz?build=2'
        from_source true
        checksum 'a' * 64
        source_checksum 'b' * 64
        source_timeout 2700
        profile_path '/etc/profile.d/custom.sh'
        gopath '/srv/Go home'
      end
    end

    it 'passes separate checksums and uses only the archive names' do
      archives = chef_run.resource_collection.select { |r| r.resource_name == :remote_file }
      expect(archives.map { |r| File.basename(r.name) }).to eq(%w(bootstrap.tar.gz custom.tar.gz))
      expect(archives.map(&:checksum)).to eq(['a' * 64, 'b' * 64])
    end
    it { is_expected.to run_execute('build-golang').with(timeout: 2700) }
    it { is_expected.to render_file('/etc/profile.d/custom.sh').with_content(/Go\\ home/) }
  end

  context 'with a shared workspace' do
    recipe do
      golang 'default' do
        manage_profile false
        preserve_workspace true
        action :remove
      end
    end
    it { is_expected.not_to delete_directory('/opt/go') }
    it { is_expected.not_to delete_directory('/opt/go/bin') }
    it { is_expected.not_to delete_file('/etc/profile.d/golang.sh') }
  end

  context 'updating installed tools' do
    recipe do
      golang_package 'example.org/hello' do
        environment 'GOPROXY' => 'direct'
        timeout 240
        install_flags ['-trimpath']
        action :update
      end
      golang_package './cmd/demo' do
        home '/home/deploy'
        build_directory '/srv/project'
        build_flags ['-tags', 'a b']
        action :build
      end
    end
    before do
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with('/opt/go/bin/hello').and_return(true)
    end
    it 'runs updates on existing binaries with the selected environment' do
      is_expected.to run_execute('go install example.org/hello@latest').with(
        command: ['/usr/local/go/bin/go', 'install', '-trimpath', 'example.org/hello@latest'],
        environment: hash_including(HOME: '/root', 'GOPROXY' => 'direct'), timeout: 240
      )
    end
    it 'builds in the selected directory without splitting arguments' do
      is_expected.to run_execute('go build -work -x ./cmd/demo').with(
        command: ['/usr/local/go/bin/go', 'build', '-tags', 'a b', './cmd/demo'],
        environment: hash_including(HOME: '/home/deploy'), cwd: '/srv/project'
      )
    end
  end
end
