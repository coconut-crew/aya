-- exercises every statement, expression and type form the child lookups handle
type Pair<T, U = string> = { first: T, second: U, ["quoted key"]: number, [number]: boolean }
type Callback<T..., R... = ...any> = (T...) -> R...
type Shape = ("circle" | "square") & { radius: number? }
type List = { string }
type Flag = true | false
type Packed = typeof(setmetatable({}, {}))

export type function identity(ty)
	return ty
end

local counter: number, label = 0, "start"
const LIMIT = 10

local function add<T>(left: number, right: number, ...: number): number
	return left + right
end

function module_table.method(self: any, value: string?)
	return `value is {value} and {self.name}`
end

@native
local function attributed()
	return nil
end

do
	local nested = { 1, 2, key = true, ["computed"] = -counter, [LIMIT] = not false }
	nested.key = nested["computed"] :: any
end

if counter > 0 then
	counter += 1
elseif label == "start" then
	counter -= 1
else
	counter = #label
end

while counter < LIMIT do
	counter += 1
	if counter == 5 then
		break
	end
end

repeat
	counter -= 1
until counter <= 0

for index = 1, LIMIT, 2 do
	print(index)
	continue
end

for key, value in pairs({}) do
	print(key, value)
end

local chosen = if counter > 0 then "positive" elseif counter < 0 then "negative" else "zero"
local grouped = (counter + 1) * 2 ^ 3 .. "x"
local instantiated = add<<number>>
local called = add(1, 2, 3)
local fn = function(...)
	return ...
end

return chosen, grouped, instantiated, called, fn
