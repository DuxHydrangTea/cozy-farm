# Find stocked items in the Bag

Open **Bag → Find in Bag**. Type an English or Vietnamese item name. You can combine languages or omit accents: `hạt wheat` finds wheat seed. Full names come first, followed by matching whole words, word beginnings and other partial names. Ties keep inventory order.

Type one family (optional), plus any name words, in any order:

| Find | English | Tiếng Việt |
| --- | --- | --- |
| Plantable seeds | `seeds` | `hạt giống` |
| Harvested crops | `crops` | `nông sản` |
| Animal products | `animal` | `chăn nuôi` |
| Workshop outputs | `crafted` | `chế biến` |
| Farm supplies | `supplies` | `vật tư` |

Add `min 3` / `ít nhất 3` for at least three, or `max 8` / `tối đa 8` for at most eight. Both limits include the number itself. For example, `crops min 3 max 8` lists harvested crops with 3–8 **in the Bag**, not the chest. Use `max 2` to find low stocks; zero-stock items are never shown. If there are no results, remove a limit or use one family at a time.

Choosing a result focuses its Bag row. It does not equip, sell or transfer the item. Filters reset when Finder closes.
