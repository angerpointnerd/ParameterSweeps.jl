using TOML

export serialize_sweep, deserialize_sweep

to_toml(x::Symbol) = string(x)

"""
    ALLOWED_SWEEP_TYPES

Module-level dict with types allowed/possible to be parsed from a serialized string object.

New sweep types can be added via [`register_sweep_type`](@Ref).
"""
const ALLOWED_SWEEP_TYPES = Dict{String, Type}(
    "Sweep" => Sweep,
    "ZipSweep" => ZipSweep,
    "ProductSweep" => ProductSweep,
    "ConcatSweep" => ConcatSweep,
)

"""
    register_sweep_type(name, type)

Add `type` to the dictionary of [`ALLOWED_SWEEP_TYPES`](@Ref).
This will allow [`deserialize_sweep`](@Ref) to handle sweeps of `type` if they are specified with the correct `name`.
The `name` should also match the name written by [`serialize_sweep`](@Ref).
"""
register_sweep_type(name, type) = ALLOWED_SWEEP_TYPES[name] = type

"""
    register_sweep_types(d::AbstractDict)

Convenience version of [`register_sweep_type`](@Ref) for a dict containing multiple `name => type` pairs to be registered.
"""
register_sweep_types(d::AbstractDict) = merge!(ALLOWED_SWEEP_TYPES, d)

"""
    read_sweep_type(d)

Wrap the key lookup in a try-catch to generate a custom error message.
"""
function read_sweep_type(d)
    try
        return ALLOWED_SWEEP_TYPES[d["type"]]
    catch e
        if e isa KeyError
            error("(De-)serialization of sweep \"$(e.key)\" is not possible. Did you forget to implement it?")
        else
            rethrow()
        end
    end
end

"""
    serialize_sweep(s::AbstractSweep)

Convert the sweep `s` into a TOML string which can be written to a file.
TOML is convenient due to being built-in as a standard library.

To use different serializers, e.g. YAML, simply use [`sweep_to_dict`](@Ref) first and then serialize the dict.
"""
function serialize_sweep(s::AbstractSweep)
    d = sweep_to_dict(s)
    io = IOBuffer()
    TOML.print(to_toml, io, d)
    return String(take!(io))
end

"""
    deserialize_sweep(s::AbstractString)

Read the TOML string `s` and reconstruct a sweep from it.

To use different serializers, e.g. YAML, simply use [`sweep_from_dict`](@Ref) on the deserialized dict.
"""
function deserialize_sweep(s::AbstractString)
    d = TOML.parse(s)
    return sweep_from_dict(d)
end

"""
    sweep_from_dict(d)

Read the dict `d` and try to interpret it as an `AbstractSweep`.

Every concrete sweep type needs to implement a method of this function (`sweep_from_dict(d, type)`) to work with [`deserialize_sweep`](@Ref).

See also [`sweep_to_dict`](@Ref).
"""
function sweep_from_dict(d)
    type = read_sweep_type(d)
    return sweep_from_dict(d, type)
end

"""
    sweep_to_dict(s)

Effectively the inverse of [`sweep_from_dict`](@Ref).

Every concrete sweep type needs to implement a method of this function to work with [`serialize_sweep`](@Ref).
"""
function sweep_to_dict(s::Sweep)
    Dict(
        "type" => "Sweep",
        "parameter" => s.parameter,
        "values" => s.values,
    )
end

function sweep_from_dict(d, ::Type{Sweep})
    return Sweep(d["parameter"], d["values"])
end

function sweep_to_dict(s::ZipSweep)
    Dict(
        "type" => "ZipSweep",
        "s1" => sweep_to_dict(s.s1),
        "s2" => sweep_to_dict(s.s2),
    )
end

function sweep_from_dict(d, ::Type{ZipSweep})
    return ZipSweep(sweep_from_dict(d["s1"]), sweep_from_dict(d["s2"]))
end

function sweep_to_dict(s::ProductSweep)
    Dict(
        "type" => "ProductSweep",
        "s1" => sweep_to_dict(s.s1),
        "s2" => sweep_to_dict(s.s2),
    )
end

function sweep_from_dict(d, ::Type{ProductSweep})
    return ProductSweep(sweep_from_dict(d["s1"]), sweep_from_dict(d["s2"]))
end

function sweep_to_dict(s::ConcatSweep)
    Dict(
        "type" => "ConcatSweep",
        "subsweeps" => sweep_to_dict.(s.subsweeps),
    )
end

function sweep_from_dict(d, ::Type{ConcatSweep})
    return ConcatSweep(sweep_from_dict.(d["subsweeps"]))
end

