# memory_rebuilder

Rebuilds first-person memories from a logbook, the way sleep turns a day into
memory. The logbook is the ground truth; every rebuilt memory carries the
content ids of the entries it came from, so a later reader can always check it
against the record. A memory with no source can't be built or parsed.

| Folder | Package | What it is |
|---|---|---|
| [packages/entries](packages/entries) | `is_memory_rebuilder_entries` | The memory entry: first-person text and its non-empty list of source entry ids |
| [packages/experiment](packages/experiment) | `memory_rebuilder_experiment` | Imports chosen transcript passages into a logbook and compares labelled notes with felt memories |
| [packages/service](packages/service) | `is_memory_rebuilder_service` | Rebuilds memories from finished conversations (not yet built) |

Logbooks, imported passages and experiment runs live outside this repo.

Run `dart analyze --fatal-infos` and `dart test` from inside a package.
