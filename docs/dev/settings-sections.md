# Adding a settings section

`windows/SettingsView.qml` renders the dashboard's Settings tab. It edits the
same service state as the quick panels, so a change in either place shows in the
other. A section has two parts, and each one has a single home.

## 1. State: a service singleton

Put the mutable property on the service that owns the domain under `services/`,
or on `config/Globals.qml` when it is a shell-wide switch. Settings writes that
one property and panels read it; never keep a second copy in the view.

## 2. View: one `windows/<Name>SettingsView.qml`

The view is the whole declaration. Root it at `SettingsSection`
(`components/SettingsSection.qml`) and give it a `key` and a `title`
(`comingSoon: true` shows the coming-soon note instead of a body):

```qml
SettingsSection {
    id: root

    key: "my"
    title: qsTr("My")

    SettingsLabel {
        id: idThingSearch

        section: root
        text: qsTr("Thing")
    }

    SettingsToggleRow {
        visible: idThingSearch.shown
        label: idThingSearch.text
        ...
    }
}
```

A searchable label is a `SettingsLabel` (`components/SettingsLabel.qml`), written
once. It registers itself on its section, so the rail search finds the section by
its title or any label, and the row reads the same object: `shown` is the
relevance check (true on an empty query), and `text` is the string the row
displays. Nothing else lists a section's labels.

- A label that reveals a group (`Bar visibility`, `Paired devices`) is a
  `SettingsLabel` the group's rows also check: `visible: idGroupSearch.shown ||
  idRowSearch.shown`.
- A row from a model declares its own `SettingsLabel` inside the delegate
  (`text: modelData.name`); it registers while the row exists, so dynamic labels
  are derived once, at the row.
- A list that no single row owns (screen names, device names a header must
  count) is one `SettingsLabel { items: ... }`; `shown` is true when any item
  matches and `shownAt(index)` tests one item.
- Do not call `SettingsFilter.matches` in a view, and do not copy a label into a
  second list. `SettingsSection.filtering` is the "is a query active" flag.

When two rows or sections share a shape, compose one shared component
(`components/SettingsToggleRow.qml`) instead of copying it.

## 3. Listing: `SettingsView.sectionTypes`

Add one line, `Component { MySettingsView {} }`, to `sectionTypes` in
`SettingsView.qml`. The rail is sorted by title, so order never matters. The view
shows the current section from its own `key`; there is no per-section block to
gate. The rail lists every section whose title or label matches the query; when
the title matches, the body filter is cleared so the whole section shows. Add the
key to the list in `docs/user/ipc.md`, which `scripts/test-settings.sh` compares
with the declared keys.

## Checklist

- [ ] State lives in one service; settings and panels bind the same property.
- [ ] The view roots at `SettingsSection` with a `key` and a `title`.
- [ ] Every searchable label is one `SettingsLabel`, and a row consults it
      (`shown`); `scripts/test-settings.sh` fails on a label no row reads.
- [ ] The view type is listed in `SettingsView.sectionTypes`.
- [ ] Repeated rows or sections share one component, not a copy.
- [ ] Add `<key>` assertions to `scripts/test-settings.sh` section 10 (mirror
      binding, shared component).
