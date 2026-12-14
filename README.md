# Dig Game (working title)

Roblox game: dig down, find hidden egg nests, outsmart the guardian, carry the egg home and hatch a pet that earns coins.

## Quick test (no tools needed)
1. Build or download `dig-game.rbxl`.
2. Roblox Studio → File → Open from File → `dig-game.rbxl` → **Play**.

## Development (Ubuntu)
```
# tools pinned in rokit.toml (rojo, luau-lsp, stylua, selene)
rokit install
rojo serve            # then in Studio: Rojo plugin → Connect
rojo build default.project.json -o dig-game.rbxl
```
