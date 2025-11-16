abstract type ToonValue end

struct ToonNull <: ToonValue end
struct ToonBool <: ToonValue
    value::Bool
end
struct ToonNumber <: ToonValue
    value::Float64
end
struct ToonString <: ToonValue
    value::String
end
struct ToonArray <: ToonValue
    value::Vector{ToonValue}
end
struct ToonObject <: ToonValue
    value::Dict{String,ToonValue}
end

using OrderedCollections

@enum Delimiter begin
    COMMA
    TAB
    PIPE
end

function delimiter_char(d::Delimiter)::Char
    d == COMMA && return ','
    d == TAB && return '\t'
    d == PIPE && return '|'
end

function char_to_delimiter(c::Char)::Union{Delimiter,Nothing}
    c == ',' && return COMMA
    c == '\t' && return TAB
    c == '|' && return PIPE
    return nothing
end

struct EncodingOptions
    indent::Int
    delimiter::Delimiter
end

EncodingOptions(; indent::Int=2, delimiter::Delimiter=COMMA) = EncodingOptions(indent, delimiter)

struct DecodingOptions
    indent::Int
    strict::Bool
end

DecodingOptions(; indent::Int=2, strict::Bool=false) = DecodingOptions(indent, strict)


toon_value(::Nothing) = ToonNull()
toon_value(x::Bool) = ToonBool(x)
toon_value(x::Number) = ToonNumber(Float64(x))
toon_value(x::String) = ToonString(x)
toon_value(x::Vector) = ToonArray([toon_value(v) for v in x])
toon_value(x::AbstractDict) = ToonObject(OrderedDict(string(k) => toon_value(v) for (k, v) in pairs(x)))

