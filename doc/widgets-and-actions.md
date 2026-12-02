# Built-in Widgets and Actions

`SduiScope` registers all 57 built-in widget types by default across four widget builder sets. If you construct a custom `SduiWidgetRegistry`, register the sets you want explicitly:

```dart
final registry = SduiWidgetRegistry()
  ..registerAll(createCoreWidgets())
  ..registerAll(createMaterialWidgets())
  ..registerAll(createCupertinoWidgets())
  ..registerAll(createFormWidgets());
```

## Core widgets (`createCoreWidgets`)

| Type | Flutter widget | Props | Actions |
|---|---|---|---|
| `sdui:text` | `Text` | `text`, `style`, `color`, `fontSize`, `fontWeight`, `maxLines`, `textAlign`, `softWrap`, `overflow`, `letterSpacing`, `lineHeight`, `underline` | — |
| `sdui:image` | `Image.network` | `url`, `width`, `height`, `fit`, `borderRadius` | — |
| `sdui:container` | `Container` | `width`, `height`, `padding`, `margin`, `color`, `borderRadius` | — |
| `sdui:column` | `Column` / `SingleChildScrollView` | `mainAxisAlignment`, `crossAxisAlignment`, `mainAxisSize`, `spacing`, `scrollable`, `scrollDirection` (`vertical`) | — |
| `sdui:row` | `Row` | `mainAxisAlignment`, `crossAxisAlignment`, `mainAxisSize`, `spacing` | — |
| `sdui:stack` | `Stack` | `alignment` | — |
| `sdui:button` | `ElevatedButton` / `OutlinedButton` / `TextButton` / `FilledButton` | `label`, `variant` (`elevated`, `outlined`, `text`, `flat`, `filled`, `tonal`) | `onTap` |
| `sdui:icon` | `Icon` | `name` (mapped via `SduiIcons`), `size`, `color` | — |
| `sdui:divider` | `Divider` | `height`, `thickness`, `color` | — |
| `sdui:spacer` | `Spacer` / `SizedBox` | `width`, `height`, `flex` | — |
| `sdui:grid` | `GridView.builder` | `columns`, `spacing`, `aspectRatio` | — |
| `sdui:list` | `ListView.builder` | `scrollDirection`, `height` (horizontal) | — |
| `sdui:card` | `Card` | `elevation`, `color`, `borderRadius` | — |
| `sdui:padding` | `Padding` | `padding` (or top-level `all`, `horizontal`, `vertical`, `left`, `top`, `right`, `bottom`) | — |
| `sdui:center` | `Center` | — | — |
| `sdui:expanded` | `Expanded` | `flex` | — |
| `sdui:visibility` | `Visibility` | `visible` | — |
| `sdui:inkwell` | `InkWell` | `borderRadius` | `onTap` |
| `sdui:safe_area` | `SafeArea` | `top`, `bottom`, `left`, `right` | — |
| `sdui:aspect_ratio` | `AspectRatio` | `ratio` | — |
| `sdui:fitted_box` | `FittedBox` | `fit` | — |
| `sdui:clip_r_rect` | `ClipRRect` | `borderRadius` | — |
| `sdui:opacity` | `AnimatedOpacity` | `opacity`, `duration` (ms) | — |
| `sdui:transform_scale` | `Transform.scale` | `scale` | — |
| `sdui:hero` | `Hero` | `tag` | — |
| `sdui:placeholder` | `Placeholder` | `color`, `strokeWidth`, `width`, `height` | — |
| `sdui:badge` | `Badge` | `label` | — |
| `sdui:chip` | `Chip` / `ActionChip` | `label`, `backgroundColor` | `onTap` |
| `sdui:error_boundary` | `SduiErrorBoundary` | — | — |

## Material widgets (`createMaterialWidgets`)

| Type | Flutter widget | Props | Actions |
|---|---|---|---|
| `sdui:list_tile` | `ListTile` | `title`, `subtitle`, `icon`, `trailing` | `onTap` |
| `sdui:switch_tile` | `SwitchListTile.adaptive` | `title`, `subtitle`, `value` | `onChange` |
| `sdui:progress` | `LinearProgressIndicator` / `CircularProgressIndicator.adaptive` | `variant` (`circular`), `value` | — |
| `sdui:fab` | `FloatingActionButton` / `FloatingActionButton.extended` | `label`, `icon` | `onTap` |
| `sdui:bottom_nav` | `NavigationBar` | `selectedIndex`, `items` (`[{icon, label}]`) | `onSelect` |
| `sdui:nav_rail` | `NavigationRail` | `selectedIndex`, `items` (`[{icon, label}]`) | `onSelect` |
| `sdui:drawer` | `Drawer` | — | — |
| `sdui:app_bar` | `AppBar` | `title`, `backgroundColor`, `foregroundColor`, `elevation` | — |
| `sdui:search_bar` | `SearchBar` | `hint` | — |
| `sdui:tab_bar` | `DefaultTabController` + `TabBar` | `tabs` (`[{label}]`) | — |
| `sdui:bottom_sheet` | Modal sheet content wrapper | `padding` | — |
| `sdui:dialog` | `AlertDialog` | `title`, `confirmLabel`, `cancelLabel` | — |

`sdui:bottom_sheet` and `sdui:dialog` are intended as root nodes inside `payload.content` for `show_bottom_sheet` and `show_dialog` actions.

## Cupertino widgets (`createCupertinoWidgets`)

| Type | Flutter widget | Props | Actions |
|---|---|---|---|
| `sdui:cupertino_button` | `CupertinoButton` / `CupertinoButton.filled` | `label`, `variant` (`filled`) | `onTap` |
| `sdui:cupertino_nav_bar` | `CupertinoNavigationBar` | `title` | — |
| `sdui:cupertino_list_tile` | `CupertinoListTile` | `title`, `subtitle` | `onTap` |
| `sdui:cupertino_switch` | `CupertinoSwitch` | `value`, `activeColor` | `onChange` |
| `sdui:cupertino_slider` | `CupertinoSlider` | `value`, `min`, `max`, `activeColor` | `onChange` |
| `sdui:cupertino_activity` | `CupertinoActivityIndicator` | `radius`, `color` | — |
| `sdui:cupertino_dialog` | `CupertinoAlertDialog` | `title` | — |

## Form widgets (`createFormWidgets`)

| Type | Flutter widget | Props | Actions |
|---|---|---|---|
| `sdui:text_field` | `TextField` | `label`, `hint`, `enabled`, `obscureText`, `readOnly`, `maxLines`, `minLines`, `maxLength`, `textAlign`, `variant` (`outlined`, `underline`), `keyboardType` | `onChange`, `onSubmitted` |
| `sdui:checkbox` | `Checkbox` | `value`, `tristate`, `enabled` | `onChange` |
| `sdui:checkbox_list_tile` | `CheckboxListTile` | `title`, `subtitle`, `value`, `enabled` | `onChange` |
| `sdui:radio` | `Radio<String>` | `value`, `groupValue`, `enabled` | `onChange` |
| `sdui:radio_list_tile` | `RadioListTile<String>` | `title`, `subtitle`, `value`, `groupValue`, `enabled` | `onChange` |
| `sdui:slider` | `Slider` | `value`, `min`, `max`, `divisions`, `label`, `enabled` | `onChange` |
| `sdui:range_slider` | `RangeSlider` | `startValue`, `endValue`, `min`, `max`, `divisions`, `startLabel`, `endLabel`, `enabled` | `onChange` |
| `sdui:switch` | `Switch.adaptive` | `value`, `enabled` | `onChange` |
| `sdui:dropdown` | `DropdownButton<String>` | `value`, `hint`, `enabled`, `items` (`[{label, value}]`) | `onChange` |

Form widgets dispatch the node's configured `onChange` / `onSubmitted` action descriptor as-is when interacted with; they do not inject the current input value into `action.payload`.

## Built-in actions

| Type | Behavior | Payload fields |
|---|---|---|
| `navigate` | Calls `ctx.navigator?.pushNamed(route)` | `route` (falls back to `action.event`) |
| `open_url` | Opens URI via `url_launcher` | `url` (falls back to `action.event`) |
| `show_snackbar` | Shows a `SnackBar` | `message` |
| `copy_to_clipboard` | Writes to system clipboard | `text` (falls back to `node.props['text']`) |
| `show_bottom_sheet` | Opens `showModalBottomSheet` in `SduiScreen` | `content` (SDUI node map) |
| `show_dialog` | Opens `showDialog` in `SduiScreen` | `content` (SDUI node map) |
| `dismiss_bottom_sheet` | Calls `ctx.navigator?.pop()` | — |
| `dispatch` | Invokes handler registered for `action.event` | Handler-defined |
| `refresh` | Falls through to a handler for `action.event` — **not** auto-wired to `SduiController.refresh()`; register a handler or call `controller.refresh()` yourself | Handler-defined |

### Debounce

Actions may set `debounceMs`. Within the window after a **successful** dispatch of the same `event`, further dispatches return success without running handlers or middleware. A **failed** attempt rolls the window back so the user can retry immediately. Debounce state is keyed by `event` only — two nodes sharing an event name share one window. Overlay actions (`show_bottom_sheet`, `show_dialog`) honour `debounceMs` and run through middleware like any other action. The screen-level `onEvent` analytics callback still fires for debounced attempts (before the debounce check).

### Overlay payload example

```json
{
  "type": "sdui:button",
  "id": "filter_btn",
  "version": 1,
  "props": { "label": "Filters", "variant": "outlined" },
  "actions": {
    "onTap": {
      "type": "show_bottom_sheet",
      "event": "open_filters",
      "payload": {
        "content": {
          "type": "sdui:bottom_sheet",
          "id": "filter_sheet",
          "version": 1,
          "props": { "padding": 16 },
          "actions": {},
          "children": [
            {
              "type": "sdui:text",
              "id": "sheet_title",
              "version": 1,
              "props": { "text": "Filter options", "style": "h3" },
              "actions": {}
            },
            {
              "type": "sdui:button",
              "id": "close_btn",
              "version": 1,
              "props": { "label": "Done" },
              "actions": {
                "onTap": {
                  "type": "dismiss_bottom_sheet",
                  "event": "close_filters",
                  "payload": {}
                }
              }
            }
          ]
        }
      }
    }
  }
}
```
