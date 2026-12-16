## Where the level is kept between runs. An adapter builds one; `save` is all or nothing.

import {Level} from "level"

## `load` gives the saved level, or none when nothing has been saved yet; `create` keeps a whole level for the first
## time; `save` replaces the rows of those numbers; `close` releases the store.
struct Store
  load: Fn[Result[Optional[Level]]]
  create: Fn[Level, Result[Void]]
  save: Fn[Map[Int, Bytes], Result[Void]]
  close: Fn[Void]
end
