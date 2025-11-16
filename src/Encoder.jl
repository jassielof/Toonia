"""
Encode a ToonValue to TOON format string
"""
function encode(value::ToonValue, options::EncodeOptions=EncodeOptions())::String
    io = IOBuffer()
    encode_value!(io, value, options, 0)
    return String(take!(io))
end

function encode_value!(io::IO, value::ToonNull, options::EncodeOptions, depth::Int)
    write(io, "null")
end

function encode_value!(io::IO, value::ToonBool, options::EncodeOptions, depth::Int)
    write(io, value.value ? "true" : "false")
end

function encode_value!(io::IO, value::ToonNumber, options::EncodeOptions, depth::Int)
    # Format as integer if whole number
    if floor(value.value) == value.value && abs(value.value) < 2^53
        write(io, string(Int64(value.value)))
    else
        write(io, string(value.value))
    end
end

function encode_value!(io::IO, value::ToonString, options::EncodeOptions, depth::Int)
    encode_string!(io, value.value, options.delimiter)
end

function encode_value!(io::IO, value::ToonArray, options::EncodeOptions, depth::Int)
    encode_array!(io, value.value, options, depth, nothing)
end

function encode_value!(io::IO, value::ToonObject, options::EncodeOptions, depth::Int)
    encode_object!(io, value.value, options, depth)
end

function encode_string!(io::IO, s::String, delimiter::Delimiter)
    if needs_quoting(s, delimiter)
        write(io, '"')
        for c in s
            if c == '\n'
                write(io, "\\n")
            elseif c == '\r'
                write(io, "\\r")
            elseif c == '\t'
                write(io, "\\t")
            elseif c == '\\'
                write(io, "\\\\")
            elseif c == '"'
                write(io, "\\\"")
            else
                write(io, c)
            end
        end
        write(io, '"')
    else
        write(io, s)
    end
end

function needs_quoting(s::String, delimiter::Delimiter)::Bool
    isempty(s) && return true

    # Check if it looks like a literal
    s in ("true", "false", "null") && return true

    # Check if it looks like a number
    looks_like_number(s) && return true

    # Check for special characters
    delim_char = delimiter_char(delimiter)
    for c in s
        if c == delim_char || c in ('\n', '\r', '"', '\\', ':', '[', ']', '{', '}', ' ')
            return true
        end
    end

    return false
end

function looks_like_number(s::String)::Bool
    isempty(s) && return false

    # Try parsing as a number
    try
        parse(Float64, s)
        return true
    catch
        return false
    end
end

function encode_object!(io::IO, obj::OrderedDict{String,ToonValue}, options::EncodeOptions, depth::Int)
    first = true
    for (key, value) in obj
        if depth > 0
            write(io, '\n')
            write_indent!(io, depth, options.indent)
        else
            # For top-level objects, add newline between entries
            if !first
                write(io, '\n')
            end
            first = false
        end

        encode_string!(io, key, options.delimiter)
        write(io, ':')

        if value isa ToonObject || value isa ToonArray
            encode_value!(io, value, options, depth + 1)
        else
            write(io, ' ')
            encode_value!(io, value, options, depth)
        end
    end
end

function encode_array!(io::IO, arr::Vector{ToonValue}, options::EncodeOptions, depth::Int, key::Union{String,Nothing})
    if !isnothing(key)
        encode_string!(io, key, options.delimiter)
    end

    if isempty(arr)
        write(io, "[0]:")
        return
    end

    # Check if it's a tabular array (all objects with same keys and primitive values)
    tabular_info = detect_tabular(arr)

    if !isnothing(tabular_info)
        # Tabular format
        write(io, '[', string(length(arr)), "]{")

        # Write field list
        for (i, field) in enumerate(tabular_info)
            i > 1 && write(io, delimiter_char(options.delimiter))
            encode_string!(io, field, options.delimiter)
        end
        write(io, "}:")

        # Write rows
        for item in arr
            write(io, '\n')
            write_indent!(io, depth + 1, options.indent)

            obj = item.value
            for (i, field) in enumerate(tabular_info)
                i > 1 && write(io, delimiter_char(options.delimiter))
                if haskey(obj, field)
                    encode_value!(io, obj[field], options, depth)
                end
            end
        end
        return
    end

    # Write array header: [length]:
    write(io, '[', string(length(arr)), "]:")

    # Check if all elements are primitives
    all_primitives = all(item -> !(item isa ToonObject || item isa ToonArray), arr)

    if all_primitives
        # Inline array
        write(io, ' ')
        for (i, item) in enumerate(arr)
            i > 1 && write(io, delimiter_char(options.delimiter))
            encode_value!(io, item, options, depth)
        end
    else
        # Multi-line array with list items
        for item in arr
            write(io, '\n')
            write_indent!(io, depth + 1, options.indent)
            write(io, "- ")
            encode_value!(io, item, options, depth + 1)
        end
    end
end

function detect_tabular(arr::Vector{ToonValue})::Union{Vector{String},Nothing}
    isempty(arr) && return nothing

    # Check if all elements are objects
    all(item -> item isa ToonObject, arr) || return nothing

    # Get fields from first object
    first_obj = arr[1].value
    fields = collect(keys(first_obj))
    isempty(fields) && return nothing

    # Check all objects have the same keys and only primitive values
    for item in arr
        obj = item.value

        # Check key count matches
        length(obj) != length(fields) && return nothing

        # Check all fields exist and are primitives
        for field in fields
            if haskey(obj, field)
                value = obj[field]
                (value isa ToonObject || value isa ToonArray) && return nothing
            else
                return nothing  # Field missing
            end
        end
    end

    return fields
end

function write_indent!(io::IO, depth::Int, indent::Int)
    spaces = depth * indent
    for _ in 1:spaces
        write(io, ' ')
    end
end
