-- Pure list ordering; no WoW API calls.
local _, ns = ...

-- previous: array of entries currently listed, in display order.
-- scanned:  array of entries found by this pulse. Entries have a unique guid.
-- Survivors keep their relative order (using fresh data), anyone gone is dropped and the
-- gap closes, and newcomers go on the end. At most `limit` entries are returned.
function ns.MergeRoster(previous, scanned, limit)
    local fresh, listed, result = {}, {}, {}
    for _, entry in ipairs(scanned) do
        fresh[entry.guid] = fresh[entry.guid] or entry
    end

    local function add(entry)
        if entry and not listed[entry.guid] and #result < limit then
            listed[entry.guid] = true
            result[#result + 1] = entry
        end
    end

    for _, entry in ipairs(previous) do add(fresh[entry.guid]) end
    for _, entry in ipairs(scanned) do add(entry) end
    return result
end
