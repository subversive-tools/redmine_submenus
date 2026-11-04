# Required for Redmine plugin initialization
require 'redmine'

# Define a module to encapsulate the macro logic
module SubMacros
  # Register the macro with Redmine
  Redmine::WikiFormatting::Macros.register do
    # Description for the macro to explain its usage
    desc "Displays a list, comma-separated list, or table view of subprojects (or current/parent projects). Options:

" +
         "{{subprojects}} -- default list view (only active subprojects at the top level are displayed)
" +
         "{{subprojects(view=comma)}} -- comma-separated list of subprojects
" +
         "{{subprojects(view=table)}} -- table view (active subprojects at the top level with no roles displayed)
" +
         "{{subprojects(view=table, roles=Manager+Developer)}} -- table view with columns for specified roles (e.g., 'Manager' and 'Developer')
" +
         "{{subprojects(view=comma, roles=Manager)}} -- comma-separated subprojects with members of role 'Manager' in parentheses
" +
         "{{subprojects(view=comma, roles_only=Manager)}} -- comma-separated list of members with role 'Manager' (without project names)
" +
         "{{subprojects(view=comma, roles_only=all, depth=0)}} -- comma-separated list of all members of the current project
" +
         "{{subprojects(view=comma, roles_only=Manager, depth=-1)}} -- comma-separated list of managers of the parent project
" +
         "{{subprojects(view=list, depth=2)}} -- nested list view showing up to 2 levels of active subprojects
" +
         "{{subprojects(view=table, depth=3, roles=all)}} -- table view showing all roles for subprojects up to 3 levels
"
    # Define the macro :subprojects
    macro :subprojects do |obj, args|
      # Ensure the macro is called within a project context
      return '' unless @project

      # Extract macro options: view (list/comma/table), roles, roles_only, and depth
      args, options = extract_macro_options(args, :view, :roles, :roles_only, :depth)
      view = (options[:view].presence || 'list').to_s.strip.downcase

      # Check whether roles_only (only members, without project names) or roles was provided
      only_members = options[:roles_only].present?
      raw_roles = (options[:roles_only].presence || options[:roles]).to_s.strip
      roles_all = raw_roles.downcase == 'all'

      # Extract and validate role names
      role_names = if raw_roles.present?
        if roles_all
          Role.all.map(&:name) # All roles if 'roles=all' or 'roles_only=all'
        else
          raw_roles.split('+').map(&:strip) # Split roles by '+'
        end
      else
        [] # No roles if neither 'roles' nor 'roles_only' is provided
      end
      roles = role_names.map { |role_name| Role.find_by_name(role_name) }.compact

      # Show role labels only when multiple specific roles are requested (not for a single role or 'all')
      show_role_labels = roles.size > 1 && !roles_all

      # Depth determines which hierarchy levels to render:
      #   depth > 0 : subprojects up to `depth` levels down (default: 1)
      #   depth == 0: current project (@project)
      #   depth < 0 : ancestor projects up to `|depth|` levels up (@project.parent, ...)
      depth = options[:depth].present? ? options[:depth].to_i : 1

      # Helper to link to a project (staying in wiki context if currently in wiki controller)
      project_link = lambda do |proj|
        link_to(proj.name, params[:controller] == 'wiki' ? project_wiki_path(proj) : project_path(proj))
      end

      # Helper to collect flat list of target projects for any depth (used by comma view and roles_only)
      collect_projects = lambda do |root_project, d|
        if d == 0
          root_project.visible? ? [root_project] : []
        elsif d < 0
          ancestors = []
          curr = root_project.parent
          steps = 0
          while curr && steps < d.abs
            ancestors << curr if curr.visible?
            curr = curr.parent
            steps += 1
          end
          ancestors
        else
          result = []
          gather_children = lambda do |p, remaining_depth|
            children = p.children.visible.to_a
            children.each do |child|
              result << child
              gather_children.call(child, remaining_depth - 1) if remaining_depth > 1
            end
          end
          gather_children.call(root_project, d)
          result
        end
      end

      # Helper to format member links for a single project (used in comma and list views when roles are given)
      format_project_members_suffix = lambda do |proj|
        return ''.html_safe if roles.empty?

        if show_role_labels
          role_parts = roles.map do |role|
            users = proj.members.select { |m| m.roles.include?(role) && m.user.present? }.map(&:user).uniq(&:id)
            next nil if users.empty?

            member_links = users.map { |u| link_to(u.name, user_path(u)) }.join(', ')
            "#{ERB::Util.html_escape(role.name)}: #{member_links}"
          end.compact
          role_parts.empty? ? ''.html_safe : " (#{role_parts.join('; ')})".html_safe
        else
          users = proj.members.select { |m| (m.roles & roles).any? && m.user.present? }.map(&:user).uniq(&:id)
          return ''.html_safe if users.empty?

          member_links = users.map { |u| link_to(u.name, user_path(u)) }.join(', ')
          " (#{member_links})".html_safe
        end
      end

      # Helper to render only members (without project names) for comma and list views
      render_only_members_view = lambda do |root_project, d, current_view|
        return '' if roles.empty?

        target_projects = collect_projects.call(root_project, d)
        return '' if target_projects.empty?

        if show_role_labels
          entries = roles.map do |role|
            users = target_projects.flat_map do |proj|
              proj.members.select { |m| m.roles.include?(role) && m.user.present? }.map(&:user)
            end.compact.uniq(&:id)
            next nil if users.empty?

            member_links = users.map { |u| link_to(u.name, user_path(u)) }.join(', ')
            "#{ERB::Util.html_escape(role.name)}: #{member_links}"
          end.compact

          return '' if entries.empty?

          if current_view == 'comma'
            entries.join('; ')
          else
            "<ul>" + entries.map { |entry| "<li>#{entry}</li>" }.join + "</ul>"
          end
        else
          users = target_projects.flat_map do |proj|
            proj.members.select { |m| (m.roles & roles).any? && m.user.present? }.map(&:user)
          end.compact.uniq(&:id)

          return '' if users.empty?

          member_links = users.map { |u| link_to(u.name, user_path(u)) }
          if current_view == 'comma'
            member_links.join(', ')
          else
            "<ul>" + member_links.map { |link| "<li>#{link}</li>" }.join + "</ul>"
          end
        end
      end

      # Helper lambda to render a single table row for a project
      render_table_row = lambda do |project, level, roles|
        indent_class = level == 0 ? '' : "table-indent-#{level}"
        row = "<tr><td class='#{indent_class}'>"
        row << "<span class='table-bullet'>&#8226;</span>" unless level == 0
        row << project_link.call(project)
        row << "</td>"
        roles.each do |role|
          members = project.members.select { |m| m.roles.include?(role) && m.user.present? }
          member_names = members.map(&:user).uniq(&:id).map { |u| link_to(u.name, user_path(u)) }.join(', ')
          row << "<td>#{member_names}</td>"
        end
        row << "</tr>"
        row
      end

      # Render a table view of subprojects
      render_table_view = lambda do |project, roles, depth|
        output = "<table border='1'>
<tr><th>#{ERB::Util.html_escape(l(:label_project))}</th>"
        roles.each { |role| output << "<th>#{role.name}</th>" }
        output << "</tr>
"

        if depth <= 0
          target_projects = collect_projects.call(project, depth)
          target_projects.each_with_index do |proj, idx|
            output << render_table_row.call(proj, idx, roles)
          end
        else
          render_table = lambda do |p, c, d, level|
            ss = p.children.visible.to_a
            return unless ss.any?

            ss.each do |s|
              c << render_table_row.call(s, level, roles)
              render_table.call(s, c, d - 1, level + 1) if d > 1
            end
          end

          render_table.call(project, output, depth, 0)
        end

        output << "</table>
"
        output
      end

      # Render a list view of subprojects
      render_list_view = lambda do |project, depth|
        if depth <= 0
          target_projects = collect_projects.call(project, depth)
          return '' if target_projects.empty?

          flat_html = "<ul>"
          target_projects.each do |proj|
            flat_html << "<li>" + project_link.call(proj) + format_project_members_suffix.call(proj) + "</li>"
          end
          flat_html << "</ul>"
          flat_html
        else
          render_list = lambda do |p, level; ss, list_html|
            ss = p.children.visible.to_a
            return '' if ss.empty?

            list_html = "<ul>"
            ss.each do |s|
              list_html << "<li>" + project_link.call(s) + format_project_members_suffix.call(s)
              list_html << render_list.call(s, level + 1) if depth > 1 && level + 1 < depth
              list_html << "</li>"
            end
            list_html << "</ul>"
            list_html
          end

          render_list.call(project, 0)
        end
      end

      # Render a comma-separated view of subprojects
      render_comma_view = lambda do |project, depth|
        target_projects = collect_projects.call(project, depth)
        return '' if target_projects.empty?

        target_projects.map do |proj|
          project_link.call(proj) + format_project_members_suffix.call(proj)
        end.join(', ')
      end

      # Choose rendering based on the specified view
      html = case view
             when 'table'
               render_table_view.call(@project, roles, depth)
             when 'comma'
               if only_members
                 render_only_members_view.call(@project, depth, 'comma')
               else
                 render_comma_view.call(@project, depth)
               end
             else
               if only_members
                 render_only_members_view.call(@project, depth, 'list')
               else
                 render_list_view.call(@project, depth)
               end
             end

      # Return the generated HTML or an empty string if nil
      html.nil? ? '' : html.html_safe
    end

    # Define the macro :subpages
    desc "Displays a list, comma-separated list, or table of subpages of a wiki page. Options:

" +
         "{{subpages}} -- default list view (only subpages at the top level are displayed)
" +
         "{{subpages(view=comma)}} -- comma-separated list of subpages
" +
         "{{subpages(view=table)}} -- table view (subpages at the top level)
" +
         "{{subpages(view=list, depth=2)}} -- nested list view showing up to 2 levels of subpages"

    macro :subpages do |obj, args|
      # Ensure the macro is called within a wiki context
      wiki_page = obj.is_a?(WikiPage) ? obj : obj.is_a?(WikiContent) ? obj.page : nil
      return '' unless wiki_page
      #return "<p>Invalid context: #{ERB::Util.html_escape(obj.inspect)}</p>".html_safe #unless wiki_page

      # Extract macro options: view (list/comma/table) and depth
      args, options = extract_macro_options(args, :view, :depth)
      view = (options[:view].presence || 'list').to_s.strip.downcase
      #return "<p>Options: #{ERB::Util.html_escape(options.inspect)}</p>".html_safe

      depth = options[:depth].present? ? options[:depth].to_i : 1

      # Helper to collect flat list of target wiki pages for any depth
      collect_pages = lambda do |root_page, d|
        if d == 0
          [root_page]
        elsif d < 0
          ancestors = []
          curr = root_page.parent
          steps = 0
          while curr && steps < d.abs
            ancestors << curr
            curr = curr.parent
            steps += 1
          end
          ancestors
        else
          result = []
          gather_children = lambda do |p, remaining_depth|
            children = WikiPage.where(parent_id: p.id).to_a
            children.each do |child|
              result << child
              gather_children.call(child, remaining_depth - 1) if remaining_depth > 1
            end
          end
          gather_children.call(root_page, d)
          result
        end
      end

      # Helper lambda to render a single row for a page
      render_page_row = lambda do |page, level|
        indent_class = level == 0 ? '' : "table-indent-#{level}"
        "<tr><td class='#{indent_class}'>#{level > 0 ? "<span class='table-bullet'>&#8226;</span>" : ""}#{link_to(page.title, project_wiki_page_path(page.project, page.title))}</td></tr>"
      end

      # Render a table view of subpages
      render_table_view = lambda do |page, depth|
        output = "<table border='1'>
<tr><th>Subpage</th></tr>
"

        if depth <= 0
          target_pages = collect_pages.call(page, depth)
          target_pages.each_with_index do |pg, idx|
            output << render_page_row.call(pg, idx)
          end
        else
          render_table = lambda do |p, c, d, level|
            ss = WikiPage.where(parent_id: p.id)
            debug_info = "<p>Parent ID: \#{p.id}, Subpages Found: \#{ss.size}, Titles: \#{ss.map(&:title).join(', ')}</p>"
            debug_info.html_safe
            return unless ss.any?

            ss.each do |s|
              c << render_page_row.call(s, level)
              render_table.call(s, c, d - 1, level + 1) if d > 1
            end
          end

          render_table.call(page, output, depth, 0)
        end

        output << "</table>
"
        output
      end

      # Render a list view of subpages
      render_list_view = lambda do |page, depth|
        if depth <= 0
          target_pages = collect_pages.call(page, depth)
          return '' if target_pages.empty?

          flat_html = "<ul>"
          target_pages.each do |pg|
            flat_html << "<li>" + link_to(pg.title, project_wiki_page_path(pg.project, pg.title)) + "</li>"
          end
          flat_html << "</ul>"
          flat_html
        else
          render_list = lambda do |p, level; ss, list_html|
            ss = WikiPage.where(parent_id: p.id)
            return '' if ss.empty?

            list_html = "<ul>"
            ss.each do |s|
              list_html << "<li>" + link_to(s.title, project_wiki_page_path(s.project, s.title))
              list_html << render_list.call(s, level + 1) if depth > 1 && level + 1 < depth
              list_html << "</li>"
            end
            list_html << "</ul>"
            list_html
          end

          render_list.call(page, 0)
        end
      end

      # Render a comma-separated view of subpages
      render_comma_view = lambda do |page, depth|
        target_pages = collect_pages.call(page, depth)
        return '' if target_pages.empty?

        target_pages.map do |pg|
          link_to(pg.title, project_wiki_page_path(pg.project, pg.title))
        end.join(', ')
      end

      # Choose rendering based on the specified view
      html = case view
             when 'table'
               render_table_view.call(wiki_page, depth)
             when 'comma'
               render_comma_view.call(wiki_page, depth)
             else
               render_list_view.call(wiki_page, depth)
             end

      # Return the generated HTML or an empty string if nil
      html.nil? ? '' : html.html_safe
    end
  end
end
