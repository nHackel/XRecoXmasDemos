# Data

![Tree, table, context menu, accordion and splitters](../assets/screens/gallery-data.jpg)

Tables show any objects; `Column`s say how to get, format and align a value. Sorting uses the
value, the search the formatted text. The selected row lands in an Observable, a right click
opens the row's menu.

```julia
rows = Observable(measurements)                         # e.g. a vector of NamedTuples
cols = [Column("ID", r -> r.id),
        Column("SNR", r -> r.snr; format = v -> "$v dB", align = :right)]
sel  = Observable{Any}(nothing)
datatable(rows, cols; selected = sel,
          menu_items = r -> ["Delete" => () -> (rows[] = filter(!=(r), rows[]))])

node = Observable("all")
tree([TreeNode("all", "All"; children = [TreeNode("p1", "Project 1"; badge = 12)])], node)
```

```@docs
Column
datatable
TreeNode
tree
contextmenu
```
