# Migrating from theme 3 to theme 4

Theme 4 is a rework for ActiveAdmin 4. ActiveAdmin 4 replaced SCSS and Sprockets with Tailwind CSS 4, ERB partials, and import maps, so theme 3 cannot run on it. On screen the result looks almost the same. In your app, a few things change.

Upgrade ActiveAdmin first, and follow ActiveAdmin's own [upgrade guide](https://github.com/activeadmin/activeadmin/blob/master/UPGRADING.md). Then switch the theme. Theme 3 stays on RubyGems as 3.3.0, with its docs in the [v3.3.0 README](https://github.com/activeadmin-plugins/active_admin_theme/blob/v3.3.0/README.md). Theme 3 fixes go to the [`3.x`](https://github.com/activeadmin-plugins/active_admin_theme/tree/3.x) branch.

## Checklist

1. In the `Gemfile`, set `gem "active_admin_theme", github: "activeadmin-plugins/active_admin_theme", tag: "v4.0.0.beta13"` (the beta is not on RubyGems) and `activeadmin` to 4.0.0.beta23 or newer. Ruby 3.3 or newer is required.
2. Remove the theme 3 lines from your stylesheet and script manifests:
   - `@import "wigu/active_admin_theme";` and any `$skin*` variable assignments
   - `//= require wigu/all` (or the individual `wigu/*` files)
3. Add the theme CSS to your Tailwind entry file and the gem's files to the Tailwind `content` globs. See the README, "CSS". If you use the gem route, run `bin/rails active_admin_theme:css` in your build and git-ignore the generated file.
4. Move your color settings from Sass variables to CSS custom properties (below).
5. Replace anything that relied on the utility navigation (below).
6. Remove calls to ActiveAdmin 3 DSL that ActiveAdmin 4 dropped (below).
7. Check your own scripts: ActiveAdmin 4 has no jQuery, and jQuery AJAX may need the CSRF token (below).

## Colors: `$skin*` variables are now `--aat-*` properties

Sass variables are gone. Set CSS custom properties instead, light on `:root` and dark under `.dark`:

| Theme 3 variable | Theme 4 property |
| --- | --- |
| `$skinPageBgColor` / `$skinPageBgColorDark` | `--aat-page-bg` |
| `$skinSurfaceColor` | `--aat-surface` |
| `$skinSurface2Color` | `--aat-surface-2` |
| `$skinSurfaceHoverColor` | `--aat-surface-hover` |
| `$skinSelectedRowColor` | `--aat-selected-row` |
| `$skinTextColor`, `$skinTextMutedColor` | `--aat-text`, `--aat-text-muted` |
| `$skinBorderColor` | `--aat-border` |
| `$skinInputBgColor`, `$skinInputBorderColor` | `--aat-input-bg`, `--aat-input-border` |
| `$skinMainSecondColor` (accent) | `--aat-accent` |
| `$skinLinkColor` | `--aat-link` |
| `$skinButtonColor`, `$skinButtonTextColor` | `--aat-button`, `--aat-button-text` |
| `$skinMainFirstColor` (header) | `--aat-header-bg` |
| `$skinMenu*` | `--aat-menu-*` |

The button color is `--aat-button`, with `--aat-button-hover` for its hover. The title band keeps theme 3's dark background in both modes (`--aat-titlebar-bg`).

Sizing variables (header padding, title bar height, and so on) are not ported. Override the Tailwind classes in the partials, or copy the partial into your app. The base text size is one property, `--aat-font-size` (12px by default).

## Utility navigation, server clock, and logout

ActiveAdmin 4 removed `build_menu :utility_navigation` and `add_logout_button_to_menu`. The theme now renders the server clock, the current user, and the logout icon in its header partial, so you no longer add them:

- Delete any `ActiveAdminTheme.add_current_user = false` line. To hide the user or the clock, override `app/views/active_admin/_header_actions.html.erb`.
- Delete any items you added to the `:utility_navigation` menu. Put the links in `app/views/active_admin/_header_links.html.erb` instead; the theme renders that partial between the clock and the current user.
- Logout still follows `config.logout_link_path`; set it to `nil` to remove the icon.

## Nested menus

ActiveAdmin 4 dropped menus deeper than one submenu level, but the theme keeps them. `menu parent: ["Customer", "Settings"]` works as it did with ActiveAdmin 3.

## JavaScript

- The theme loads as ES modules through `ActiveAdmin.importmap`, not through Sprockets. A pin in your own `config/importmap.rb` does not load on ActiveAdmin pages; pin your scripts into `ActiveAdmin.importmap` (README, "JavaScript").
- `theme_toggle.js` is rewritten as `active_admin_theme/theme_toggle`. The header switch cycles auto, light and dark, and keeps ActiveAdmin 4's `theme` key in `localStorage`, so a choice made in theme 3 is not carried over.
- `scrollbar_width.js` is gone. The header no longer uses `100vw`, so it is not needed.
- `data-confirm` asks in a dialog on the page (`active_admin_theme/styled_confirm`), not in the browser's own:
  - A jsbundling host imports `@activeadmin-plugins/active_admin_theme/styled_confirm`.
  - Code that calls `window.confirm` itself keeps the browser's dialog. Its specs pass `styled: false` to `accept_confirm`.
  - A `confirm:complete` listener gets `false` when the dialog opens and `true` after **Confirm**. A listener that expects one call with the final answer breaks.
- `ActiveAdmin.ModalDialog` is gone with jQuery UI. The opt-in `active_admin_theme/modal_dialog` script brings it back with the same signature. Code that found the dialog through jQuery UI's markup should use the form the function returns, or the `aat:modal-dialog:open` event.
- `table_crisscross.js` is rewritten without jQuery as `active_admin_theme/table_crisscross`, and loads by default. The `td.selected` marker is now `td[data-selected]`. A cell click now also ticks the row's batch checkbox; `ActiveAdminTheme.row_click_selects = false` restores the v3 behavior.
- `server_clock.js` is rewritten as `active_admin_theme/server_clock`. It reads `data-servertime-epoch` and `data-servertime-zone` from `[data-server-clock]`; the old `data-servertime` wall-clock format is not supported.
- Date and datetime inputs become ISO text fields (`active_admin_theme/date_input`; README, "Date inputs"). Each input now sits inside a `span.aat-date-input` wrapper with a calendar button and a hidden native input:
  - Code that walks siblings from the input breaks. An `after()` or `next()` hint lands inside the wrapper, and a script that runs again adds it twice; `prev("label")` no longer finds the label. Find related elements through the field container: `input.closest("li")` in a form, `.closest(".filters-form-field")` in the filters, `.closest(".aat-confirm-field")` in a dialog.
  - A datetime field takes `YYYY-MM-DD HH:MM`, and seconds only where the input's `step` allows them, as the native input does. Without a `step` attribute the browser's step is 60 seconds, so `14:23:07` is invalid and blocks the submit; formtastic's `as: :datetime_picker` sets `step="1"`, which takes any seconds. The param keeps the native `T` format.
  - Add `data-aat-native-date` to an input that must stay native.
- jQuery AJAX can lose the CSRF token. ActiveAdmin 3 apps often loaded `jquery-ujs`, which adds `X-CSRF-Token` to every jQuery request. ActiveAdmin 4 uses `@rails/ujs`, which adds that header only if `window.jQuery` exists when it starts; a bundle that sets `window.jQuery` later, such as a deferred script, sends no token. In production `POST`, `PUT` and `DELETE` requests then fail with `422`, while tests usually turn forgery protection off and pass. If your app calls `$.ajax` or `$.post` and no longer loads `jquery-ujs`, add a prefilter after jQuery loads:

  ```js
  $.ajaxPrefilter((options, _original, xhr) => {
    const token = document.querySelector("meta[name=csrf-token]")?.content
    if (!options.crossDomain && token) xhr.setRequestHeader("X-CSRF-Token", token)
  })
  ```

  Code that builds a hidden form field from `$.rails.csrfToken()` or `$.rails.csrfParam()` breaks the same way. `@rails/ujs` sets `$.rails` only when it finds jQuery at start, so the call throws a `TypeError` and the form never submits. Read the token and the param name from the `csrf-token` and `csrf-param` meta tags instead.

## DSL

| Theme 3 / ActiveAdmin 3 | Theme 4 |
| --- | --- |
| `columns` / `column` | Restored by the theme, with a ratio string and a `mobile:` option. `column span: N` still works. |
| `column min_width:` / `max_width:` | Not supported: they end up as HTML attributes. Two 48% columns and a 100% one wrapped to a second row in v3, and are three equal columns now. Use a second `columns` row instead. |
| `tabs` / `tab` | Restored by the theme. |
| `f.inputs` inside a `panel` | Both draw a box, as in v3. Drop the `panel` and give its title to `f.inputs`. |
| `panel` around `sidebar` and show `attributes_table` | Restored by the theme. |
| `Panel#header_action` | Removed. |
| `config.site_title_image` | Removed by ActiveAdmin 4. Set `ActiveAdminTheme.site_title_image` instead. |
| `data-confirm` | Asks in a styled dialog. `ActiveAdminTheme.styled_confirm = false` keeps the browser's own. Specs that use `accept_confirm` need `require "active_admin_theme/capybara"` or the theme's page objects. |
| Select search requests | A `searchable_select_options` endpoint does not write the session, so searching does not extend a session timeout such as Devise's `:timeoutable`. Page loads and submits still do. `ActiveAdminTheme.searchable_select_skip_session = false` brings it back, with the risk that a late reply loses a flash. |
| `batch_action form:` | Removed by ActiveAdmin 4, restored by the theme in the ActiveAdmin 3 format as a `confirm_dialog`. `confirm:` becomes the dialog title. As in ActiveAdmin 3, `inputs` drops a field that a script adds to the dialog; read it from `params[:batch_action_inputs]`. |
| `dropdown_menu` in action items | Restored by the theme as `dropdown_menu_tag`, because an `action_item` block returns a string. `dropdown_menu` works in page bodies. |
| `index_as_blog`, `index_as_block`, `index_as_grid`, `index_column` | Removed by ActiveAdmin 4. |
| Sortable has-many forms | Removed by ActiveAdmin 4. |

Extensions that depend on ActiveAdmin 3 internals (calendar, table footer, and others) are not part of this gem and may block your migration.

## Tests that read the page

- Status tags are uppercase through CSS, as in theme 3. A browser driver reads `PENDING` where the HTML says `Pending`, so compare status tag text ignoring case. The theme's `StatusTag` page object and the base gem's `have_cell` and `have_row` already do.
- Flash messages and page links come from the theme's own partials. Select them by `.aat-flash[data-flash="notice"]` (or `alert`, `warning`, `error`; v3 apps that set `flash[:warning]` keep seeing it) and `a.aat-page-next`, not by ActiveAdmin's utility classes. The theme's page objects already do.
- When the comments of a record fit on one page, the theme hides the "Displaying ... comments" line under them. Specs that expect that text should check the panel title, "All Comments (N)", instead.

## Not ported

- Trix and ActionText theming.
- Pinned bars.
- The `$skin*` sizing variables.

Open an issue if you need one of these.
