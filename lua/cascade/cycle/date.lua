---@module 'cascade.cycle.date'
--- Increment/decrement the year/month/day segment of an ISO date
--- (`YYYY-MM-DD`) under the cursor.
---
--- Vim's native `<C-a>`/`<C-x>` only sees the numeric island touching the
--- cursor -- e.g. just `"31"` in `"2024-01-31"` -- so incrementing the last
--- day of a month produces an invalid date (`"32"`) instead of rolling over
--- into the next month. This finds the full date containing the cursor,
--- works out which segment (year/month/day) the cursor sits on, and counts in
--- days of the Gregorian calendar. Not with `os.time`: on Windows it knows no
--- date before 1970, so a birthday fell through to the native key, which reads
--- the "-" as a minus sign and steps the wrong way. A month or year step into a
--- month that is too short for the day stops at the last day of that month.

local M = {}

local PATTERN = "%d%d%d%d%-%d%d%-%d%d"

--- Find the ISO date touching `col0` in `line`, if any.
---@param line string
---@param col0 integer # 0-based cursor byte column.
---@return integer|nil s0, integer|nil e0, string|nil text # 0-based half-open span [s0, e0).
function M.span(line, col0)
  local start_at = 1
  while true do
    local s, e = line:find(PATTERN, start_at)
    if not s then
      return nil, nil, nil
    end
    local s0, e0 = s - 1, e -- string.find is 1-based inclusive; e is already the exclusive 0-based end.
    if col0 >= s0 and col0 < e0 then
      return s0, e0, line:sub(s, e)
    end
    if col0 < e0 then
      return nil, nil, nil -- past the cursor already; no earlier match can reach it either.
    end
    start_at = e + 1
  end
end

---@internal
--- Which segment the cursor is in, given the date starts at `s0`.
---@param col0 integer
---@param s0 integer
---@return "year"|"month"|"day"
local function segment_at(col0, s0)
  local off = col0 - s0
  if off <= 3 then
    return "year"
  elseif off <= 6 then
    return "month"
  end
  return "day"
end

---@internal
--- Day number of a date (0 is 1970-01-01). `month` and `day` may lie outside
--- their range and count on from there: day 0 is the last day of the month
--- before.
---@param year integer
---@param month integer
---@param day integer
---@return integer
local function day_number(year, month, day)
  year = year + math.floor((month - 1) / 12)
  month = (month - 1) % 12 + 1
  -- Years start in March here, so the leap day is the last day of the year.
  local y = month <= 2 and year - 1 or year
  local era = math.floor(y / 400)
  local yoe = y - era * 400
  local doy = math.floor((153 * ((month + 9) % 12) + 2) / 5)
  local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
  return era * 146097 + doe - 719468 + day - 1
end

---@internal
--- The date of a day number, the inverse of `day_number`.
---@param n integer
---@return integer year, integer month, integer day
local function date_of(n)
  n = n + 719468
  local era = math.floor(n / 146097)
  local doe = n - era * 146097
  local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
  local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
  local mp = math.floor((5 * doy + 2) / 153)
  local day = doy - math.floor((153 * mp + 2) / 5) + 1
  local month = mp < 10 and mp + 3 or mp - 9
  local year = yoe + era * 400 + (month <= 2 and 1 or 0)
  return year, month, day
end

--- Step the year/month/day segment under `col0` by `delta`. Days count across
--- month ends (Jan 31 + 1 day is Feb 1). Months and years keep the day, or take
--- the last day of a shorter month (Jan 31 + 1 month is Feb 28/29, Feb 29 + 1
--- year is Feb 28). Several months are one step, not a chain: Jan 31 + 2 months
--- is Mar 31, a chain would have lost the 31 in February.
---@param line string
---@param col0 integer
---@param delta integer # how far, negative for backward.
---@return integer|nil s0, integer|nil e0, string|nil replacement
function M.step(line, col0, delta)
  local s0, e0, text = M.span(line, col0)
  if not s0 then
    return nil, nil, nil
  end
  ---@cast e0 integer
  ---@cast text string
  local y, mo, d = text:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
  if not y then
    return nil, nil, nil
  end
  local t = { year = tonumber(y), month = tonumber(mo), day = tonumber(d) }
  local seg = segment_at(col0, s0)
  t[seg] = t[seg] + delta
  if seg ~= "day" then
    -- Day 0 of the next month is the last day of this one.
    local _, _, last = date_of(day_number(t.year, t.month + 1, 0))
    t.day = math.min(t.day, last)
  end
  local year, month, day = date_of(day_number(t.year, t.month, t.day))
  -- Four digits are all the format has.
  if year < 0 or year > 9999 then
    return nil, nil, nil
  end
  local repl = ("%04d-%02d-%02d"):format(year, month, day)
  return s0, e0, repl
end

return M
