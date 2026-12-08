-- Extra autostart processes.
-- o.launch_on_start("my-service")

-- Prepend /usr/local/bin ahead of /usr/share/omarchy/bin so local wrappers
-- (such as /usr/local/bin/omarchy-launch-shell for the RJ startup cover) run first.
local omarchy_bin = (os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/bin"
local local_bin = "/usr/local/bin"
local kept = { local_bin, omarchy_bin }
for entry in (os.getenv("PATH") or "/usr/local/bin:/usr/bin"):gmatch("[^:]+") do
  if entry ~= local_bin and entry ~= omarchy_bin then
    table.insert(kept, entry)
  end
end
hl.env("PATH", table.concat(kept, ":"))
