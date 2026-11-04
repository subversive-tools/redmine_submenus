# Plugin submenus
require 'redmine'

Redmine::Plugin.register :redmine_submenus do
  name 'Submenus'
  author 'Stefan Mischke'
  description 'Adds dropdown menus to project titles and wiki titles and provides wiki macros, to easily navigate to sub projects or sub pages. Quasi the counterpart to the breadcrumb trail'
  version '0.3.0'
  url 'https://github.com/subversive-tools/redmine_submenus'
  author_url 'https://github.com/modoq'

  requires_redmine version_or_higher: '4.0.0'

  # Plugin settings
  settings default: {
    'show_subprojects_menu' => '1',
    'show_subwiki_menu' => '1',
    'dropdown_menu_symbol' => '»'
  }, partial: 'settings/sub_settings'
end

# Load hooks, macros, and patches via Rails.root plugin path (so Zeitwerk and symlinked dev environments use the exact same path)
plugin_lib_dir = File.join(Rails.root, 'plugins', 'redmine_submenus', 'lib')
[
  'sub_menu_patches',
  'wiki_content_hook',
  'new_subproject_patch',
  'sub_macros'
].each do |file|
  require File.join(plugin_lib_dir, file)
end

apply_submenus_patches = proc do
  unless ApplicationHelper.included_modules.include?(SubMenuPatches::ApplicationHelperPatch)
    ApplicationHelper.send(:include, SubMenuPatches::ApplicationHelperPatch)
  end

  unless Redmine::MenuManager::MenuHelper.included_modules.include?(NewSubprojectPatch::MenuManagerPatch)
    Redmine::MenuManager::MenuHelper.send(:include, NewSubprojectPatch::MenuManagerPatch)
  end

  unless Redmine::WikiFormatting::Macros.available_macros.key?(:subprojects)
    load File.join(plugin_lib_dir, 'sub_macros.rb')
  end
end

apply_submenus_patches.call
unless defined?(Redmine::PluginLoader)
  Rails.configuration.to_prepare(&apply_submenus_patches)
end
