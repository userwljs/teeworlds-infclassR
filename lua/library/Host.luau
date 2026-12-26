local globals = getfenv()

local Host = {}

function Host.export(name: string, value: any)
    globals[name] = value
end

return Host
