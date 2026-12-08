# Redmine Sub-Menus Plugin

> Transform your Redmine navigation with intelligent dropdown menus for subprojects and wiki subpages, plus flexible wiki macros for project hierarchies and team roles.

![Version](https://img.shields.io/badge/version-0.3.0-blue.svg)
[![Redmine](https://img.shields.io/badge/Redmine-4.x%20%7C%205.x%20%7C%206.x%20%7C%207.x-red.svg?logo=redmine)](https://www.redmine.org/)
[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

## 🚀 What is Sub-Menus?

The Sub-Menus plugin enhances how you navigate and reference projects and wiki pages in Redmine, acting as the counterpart to the breadcrumb trail.

**Core Features:**
- 🧭 **Smart Navigation**: Dropdown menus next to project titles and wiki page headings for instant access to subprojects and wiki subpages
- 🎯 **Flexible Wiki Macros**: Display subprojects or wiki subpages as nested lists, comma-separated inline links, or tables
- 👥 **Role & Member Queries**: Display project members by role across subprojects, the current project (`depth=0`), or parent projects (`depth=-1`)
- 🔧 **Easy Integration**: Works seamlessly across Redmine 4.x, 5.x, 6.x, and 7.x

## 📷 Screenshots

### Project Navigation with Dropdown
![Project dropdown showing subprojects with quick navigation](https://github.com/user-attachments/assets/a22f9dc3-65c9-42e8-b7a6-2216acc74f69)

## 🛠️ Installation

### Compatibility & Requirements

| Plugin Version | Redmine Version | Rails / Ruby | Status |
| :--- | :--- | :--- | :--- |
| **0.3.x** | **Redmine 4.x, 5.x, 6.x, 7.x** | Rails 5.2 – 8.1 / Ruby 2.7 – 4.0 | ✅ Tested & Supported |

- **Redmine**: Version 4.0.0 or higher (tested on 4.2, 5.1, 6.1, and 7.0)
- **Ruby**: Compatible with your Redmine installation
- **Permissions**: Admin access for initial setup

### Quick Setup

1. **Download & Extract**
   ```bash
   cd /path/to/redmine/plugins
   git clone https://github.com/subversive-tools/redmine_submenus.git
   ```

2. **Restart Redmine**
   ```bash
   # For development
   bundle exec rails server

   # For production (passenger/nginx)
   sudo systemctl restart redmine
   ```

3. **Configure Plugin**
   - Navigate to **Administration → Plugins**
   - Click **Configure** next to "Submenus"
   - Enable desired features and customize the dropdown symbol

## 📖 Usage Guide

### 1. Navigation Dropdowns

**Project Dropdowns**
- Appear automatically next to project titles when subprojects exist
- Show accessible subprojects at every level, indented to reflect their hierarchy
- Maintain current tab context (Overview, Issues, Wiki, etc.)

**Wiki Dropdowns**
- Display on wiki pages that have child pages
- Provide quick access to subpages
- Respect user permissions

### 2. Wiki Macros

#### `{{subprojects}}` - Project Lists & Member Queries

**Basic Usage**
```wiki
{{subprojects}}
{{subprojects(view=comma)}}
{{subprojects(view=table)}}
```

**Parameters**

| Parameter | Values | Default | Description |
|-----------|--------|---------|-------------|
| `view` | `list`, `comma`, `table` | `list` | Output format: bulleted list, comma-separated inline links, or table |
| `depth` | `1`, `2+`, `0`, `-1`, `-2`, ... | `1` | Hierarchy direction & depth:<br>• `1`, `2`, ...: subprojects up to `n` levels down<br>• `0`: current project itself<br>• `-1`, `-2`, ...: parent / ancestor projects up to `\|n\|` levels up |
| `roles` | `Manager`, `Manager+Developer`, `all` | *(none)* | Displays members of the specified role(s) alongside each project:<br>• Single role or `all`: `Project A (Anna, Ben)` (without role prefix)<br>• Multiple roles: `Project A (Manager: Anna; Developer: Ben, Clara)`<br>• In `table` view: adds a column per role |
| `roles_only` | `Manager`, `Manager+Developer`, `all` | *(none)* | Displays **only the members** (deduplicated, without project names) in `comma` or `list` view:<br>• Single role or `all`: `Anna, Ben, Clara`<br>• Multiple roles: `Manager: Anna, David; Developer: Ben, Clara` |

**Examples & Output**

```wiki
# Comma-separated subprojects
{{subprojects(view=comma)}}
→ Project Alpha, Project Beta

# Subprojects with a single role (role label omitted automatically)
{{subprojects(view=comma, roles=Manager)}}
→ Project Alpha (Anna), Project Beta (Anna, David)

# Subprojects with multiple roles (role labels shown)
{{subprojects(view=comma, roles=Manager+Developer)}}
→ Project Alpha (Manager: Anna; Developer: Ben, Clara), Project Beta (Manager: Anna, David; Developer: Ben)

# Only members (without project names, deduplicated across subprojects)
{{subprojects(view=comma, roles_only=Manager)}}
→ Anna, David

{{subprojects(view=comma, roles_only=Manager+Developer)}}
→ Manager: Anna, David; Developer: Ben, Clara

{{subprojects(view=comma, roles_only=all)}}
→ Anna, Ben, Clara, David

# Current project members (depth=0)
{{subprojects(view=comma, roles_only=all, depth=0)}}
→ All members of the current project

# Parent project managers (depth=-1)
{{subprojects(view=comma, roles_only=Manager, depth=-1)}}
→ Managers of the parent project

# Nested list with roles across 2 subproject levels
{{subprojects(view=list, roles=Manager+Developer, depth=2)}}

# Table with role columns across 3 subproject levels
{{subprojects(view=table, depth=3, roles=Manager+Developer)}}
```

#### `{{subpages}}` - Wiki Navigation

**Usage**
```wiki
{{subpages}}
{{subpages(view=comma)}}
{{subpages(view=list, depth=2)}}
{{subpages(view=table, depth=2)}}
{{subpages(view=comma, depth=-1)}}
```

**Parameters:**
- `view`: `list` (default), `comma`, or `table`
- `depth`: `1` (direct child pages, default), `2+` (nested child pages), `0` (current wiki page), `-1`, `-2`, ... (parent/ancestor wiki pages)

## ⚙️ Configuration

### Plugin Settings

Access via **Administration → Plugins → Submenus → Configure**

| Setting | Description | Default |
|---------|-------------|---------|
| Show Subprojects Menu | Enable project dropdowns | ✅ Enabled |
| Show Subwiki Menu | Enable wiki page dropdowns | ✅ Enabled |
| Dropdown Menu Symbol | Icon for dropdown trigger | `»` |

## 🎨 Customization

### CSS Styling

The plugin includes CSS classes in `assets/stylesheets/submenus.css` for customization:

```css
/* Dropdown menus */
.drdn { /* Dropdown container */ }
.drdn-trigger { /* Clickable trigger */ }
.drdn-content { /* Dropdown content */ }

/* Table indentation */
.table-indent-1 { /* Level 1 indentation */ }
.table-bullet { /* Bullet point for nested table rows */ }
```

## 🔧 Troubleshooting

### Common Issues

**Dropdown not appearing?**
- Check plugin is enabled in **Administration → Plugins → Submenus → Configure**
- Verify user has access to subprojects/subpages
- Ensure subprojects exist and are active

## 🤝 Contributing

We welcome contributions! Here's how to get started:

1. **Fork** the repository
2. **Create** a feature branch (`git checkout -b feature/amazing-feature`)
3. **Commit** your changes (`git commit -m 'Add amazing feature'`)
4. **Push** to the branch (`git push origin feature/amazing-feature`)
5. **Open** a Pull Request

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 📞 Support

- 🐛 **Issues**: [GitHub Issues](https://github.com/subversive-tools/redmine_submenus/issues)
- 💬 **Discussions**: [GitHub Discussions](https://github.com/subversive-tools/redmine_submenus/discussions)
- 📧 **Contact**: [Project Author](https://github.com/modoq)
