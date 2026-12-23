# frozen_string_literal: true

provides :golang_package
unified_mode true

default_action :install

property :package_name, String, name_property: true
property :version, String, default: 'latest'
property :install_dir, String, default: '/usr/local'
property :gopath, String, default: '/opt/go'
property :gobin, String, default: '/opt/go/bin'
property :gocache, String, default: '/tmp/go'
property :owner, String, default: 'root'
property :group, String, default: 'root'
property :binary_name, String, default: lazy { ::File.basename(package_name) }

property :home, String, default: lazy { owner == 'root' ? '/root' : "/home/#{owner}" }
property :environment, Hash, default: {}
property :timeout, Integer, callbacks: { 'must be positive' => proc(&:positive?) }
property :build_directory, String, default: lazy { gocache }
property :build_flags, Array, default: %w(-work -x)
property :install_flags, Array, default: []

action_class do
  def go_install_target
    "#{new_resource.package_name}@#{new_resource.version}"
  end

  def go_environment
    {
      PATH: "#{new_resource.install_dir}/go/bin:#{new_resource.gobin}:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin",
      GOPATH: new_resource.gopath,
      GOBIN: new_resource.gobin,
      GOCACHE: new_resource.gocache,
      HOME: new_resource.home,
    }.merge(new_resource.environment)
  end
end

action :install do
  directory new_resource.gocache do
    recursive true
    owner new_resource.owner
    group new_resource.group
    mode '0755'
  end

  execute "go install #{go_install_target}" do
    command [::File.join(new_resource.install_dir, 'go/bin/go'), 'install', *new_resource.install_flags, go_install_target]
    user new_resource.owner
    group new_resource.group
    environment go_environment
    timeout new_resource.timeout if new_resource.timeout
    not_if { ::File.exist?(::File.join(new_resource.gobin, new_resource.binary_name)) }
  end
end

action :update do
  directory new_resource.gocache do
    recursive true
    owner new_resource.owner
    group new_resource.group
    mode '0755'
  end

  execute "go install #{go_install_target}" do
    command [::File.join(new_resource.install_dir, 'go/bin/go'), 'install', *new_resource.install_flags, go_install_target]
    user new_resource.owner
    group new_resource.group
    environment go_environment
    timeout new_resource.timeout if new_resource.timeout
  end
end

action :build do
  directory new_resource.gocache do
    recursive true
    owner new_resource.owner
    group new_resource.group
    mode '0755'
  end

  execute "go build -work -x #{new_resource.package_name}" do
    user new_resource.owner
    group new_resource.group
    cwd new_resource.build_directory
    command [::File.join(new_resource.install_dir, 'go/bin/go'), 'build', *new_resource.build_flags, new_resource.package_name]
    environment go_environment
    timeout new_resource.timeout if new_resource.timeout
  end
end

action :remove do
  file ::File.join(new_resource.gobin, new_resource.binary_name) do
    action :delete
  end
end
