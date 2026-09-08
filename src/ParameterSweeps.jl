module ParameterSweeps

using Markdown

export AbstractSweep
# Need only Sweep, the others can be constructed with `+` and `*` from Base.
export Sweep, parameter_names
export ⊕
export rand_interval, RandomSweep
export print_sweep

import Base: length, keys, iterate, getindex, firstindex, lastindex, eachindex, eltype

merge_namedtuple_types(::Type{NamedTuple{T1, V1}}, ::Type{NamedTuple{T2, V2}}) where {T1, T2, V1, V2} = NamedTuple{(T1..., T2...), Tuple{fieldtypes(V1)..., fieldtypes(V2)...}}

"""
    AbstractSweep

Abstract supertype for all sweeps. A sweep contains a combination of parameter values that will be sweeped over (a simulation for every entry will be started).
"""
abstract type AbstractSweep end

"""
    length(s::AbstractSweep)

Return the number of entries (equal to the length of the iterator) of `s`.
"""
function length end

keys(s::AbstractSweep) = 1:length(s)

# Force julia to infer types of the iterated sweep whenever possible
# This will allow e.g. `collect(Sweep(:a, 1:10))` to return a vector with concrete eltype instead of `Vector{Any}`
# see e.g. https://stackoverflow.com/a/54749303
Base.IteratorEltype(::Type{<:AbstractSweep}) = Base.EltypeUnknown()

"""
    parameter_names(s::AbstractSweep)

Return all the `parameter_names` involved in `s`.
"""
function parameter_names end

"""
    Sweep{T} <: AbstractSweep

A parameter sweep is simply a pair of the `parameter` name and the `values` it should be swept over.

The most important feature of a sweep is that we can iterate over it,
e.g. to update the configs for simulations or to get labels for plots.

Combining sweeps can be done in several ways:

- "adding" sweeps of the same length works like `zip(sweep1, sweep2)` and returns a `ZipSweep` object.
- "multiplying" sweeps of arbitrary length works like `Iterators.product(sweep1, sweep2)` and returns a `ProductSweep` object.
- "concatenating" sweeps of arbitrary length works like `vcat(sweep1, sweep2)` and returns a `ConcatSweep` object.
  This requires that the keys of all concatted sweeps are identical.

The compound sweep types can be constructed manually or intuitively via the `+`, `*`, and `⊕` operators, respectively.
"""
struct Sweep{T} <: AbstractSweep
    parameter::Symbol
    values::Vector{T}
end

Sweep(parameter::Symbol, values) = Sweep(Symbol(parameter), vec(collect(values)))
Sweep(parameter::AbstractString, values) = Sweep(Symbol(parameter), values)

length(s::Sweep) = length(s.values)
eltype(s::Sweep{T}) where T = NamedTuple{(s.parameter,), Tuple{T}}
parameter_names(s::Sweep) = (s.parameter, )

"""
    iterate(s::Sweep)
    iterate(s::Sweep, state)

Iterate over the individual elements of the sweep `s`.
Each element in the iteration is a named tuple `(; parameter = value)`,
where `parameter` is the parameter name of `s` and `value` iterates through `s`'s values.
"""
function iterate(s::Sweep)
    next = iterate(s.values)
    if next !== nothing
        i, state = next
        return eltype(s)((i,)), state
    else
        return nothing
    end
end

function iterate(s::Sweep, state)
    next = iterate(s.values, state)
    if next !== nothing
        i, state = next
        return eltype(s)((i,)), state
    else
        return nothing
    end
end

getindex(s::Sweep, i::Integer) = eltype(s)((getindex(s.values, i),))
getindex(s::AbstractSweep, indexes) = [getindex(s, i) for i in indexes]

# We use `Vector` internally, so indexing is guaranteed to be 1-based.
firstindex(s::Sweep) = 1
lastindex(s::Sweep) = length(s)

"""
    ZipSweep <: AbstractSweep

Combine two sweeps which are simulatenously advanced during iteration (only works for sweeps of the same length).
Just as `zip` does for other iterators.

### Fields

- `s1::AbstractSweep`
- `s2::AbstractSweep`

"""
struct ZipSweep{S1, S2} <: AbstractSweep
    s1::S1
    s2::S2
    function ZipSweep(s1::S1, s2::S2) where {S1 <: AbstractSweep, S2 <: AbstractSweep}
        if length(s1) != length(s2)
            throw(DomainError((s1, s2), "Can only zip sweeps of the same length."))
        end
        new{S1, S2}(s1, s2)
    end
end

"""
    ZipSweep(s1, s2, s3, s...)

Allow recursive construction of arbitrary zips.
"""
function ZipSweep(s1, s2, s3, s...)
    ZipSweep(ZipSweep(s1, s2), s3, s...)
end

length(s::ZipSweep) = length(s.s1)
eltype(s::ZipSweep) = merge_namedtuple_types(eltype(s.s1), eltype(s.s2))
parameter_names(s::ZipSweep) = (parameter_names(s.s1)..., parameter_names(s.s2)...)

"""
    iterate(s::ZipSweep)
    iterate(s::ZipSweep, (state1, state2))

Iterate over the `ZipSweep` where each element is the concatenation of the iteration elements of the respective subsweeps.

Example:

```julia-repl
julia> collect(Sweep(:a, 1:3) + Sweep(:b, 4:6))
3-element Vector{@NamedTuple{a::Int64, b::Int64}}:
 (a = 1, b = 4)
 (a = 2, b = 5)
 (a = 3, b = 6)
```

Note, a `ZipSweep` can be constructed using `+`.
"""
function iterate(s::ZipSweep)
    next1, next2 = iterate(s.s1), iterate(s.s2)
    # s1 and s2 have the same length
    if next1 !== nothing
        rules1, state1 = next1
        rules2, state2 = next2
        return (; rules1..., rules2...), (state1, state2)
    else
        return nothing
    end
end

function iterate(s::ZipSweep, (state1, state2))
    next1, next2 = iterate(s.s1, state1), iterate(s.s2, state2)
    if next1 !== nothing
        rules1, state1 = next1
        rules2, state2 = next2
        return (; rules1..., rules2...), (state1, state2)
    else
        return nothing
    end
end

getindex(s::ZipSweep, i::Integer) = (; getindex(s.s1, i)..., getindex(s.s2, i)...)

firstindex(s::ZipSweep) = firstindex(s.s1)
lastindex(s::ZipSweep) = lastindex(s.s1)

"""
    ProductSweep <: AbstractSweep

Combine two sweeps which are iterated over like `Iterators.product` would do.
"""
struct ProductSweep{S1 <: AbstractSweep, S2 <: AbstractSweep} <: AbstractSweep
    s1::S1
    s2::S2
end

"""
    ProductSweep(s1, s2, s3, s...)

Allow recursive construction of arbitrary product sweeps.
"""
function ProductSweep(s1, s2, s3, s...)
    ProductSweep(ProductSweep(s1, s2), s3, s...)
end

length(s::ProductSweep) = length(s.s1) * length(s.s2)
eltype(s::ProductSweep) = merge_namedtuple_types(eltype(s.s1), eltype(s.s2))
parameter_names(s::ProductSweep) = (parameter_names(s.s1)..., parameter_names(s.s2)...)

"""
    iterate(s::ProductSweep)
    iterate(s::ProductSweep, (state1, state2))

Always iterate the first entry, if this is finished, start the first iterator anew and advance second one.
Works as `Iterators.product` would.
"""
function iterate(s::ProductSweep)
    next1, next2 = iterate(s.s1), iterate(s.s2)
    if next1 === nothing || next2 === nothing
        return nothing
    else
        rules1, state1 = next1
        rules2, state2 = next2
        return (; rules1..., rules2...), (state1, (rules2, state2))
    end
end

function iterate(s::ProductSweep, (state1, (rules2, state2)))
    next1 = iterate(s.s1, state1)
    if next1 === nothing
        # Wrap around
        next2 = iterate(s.s2, state2)
        if next2 === nothing
            return nothing
        end
        rules1, state1 = iterate(s.s1)
        rules2, state2 = next2

        return (; rules1..., rules2...), (state1, (rules2, state2))
    else
        rules1, state1 = next1
        return (; rules1..., rules2...), (state1, (rules2, state2))
    end
end

getindex(s::ProductSweep, i::Integer) = (; getindex(s.s1, mod1(i, length(s.s1)))..., getindex(s.s2, div(i - 1, length(s.s1)) + 1)...)

firstindex(s::ProductSweep) = firstindex(s.s1)
lastindex(s::ProductSweep) = firstindex(s) + length(s) - 1

"""
    ConcatSweep <: AbstractSweep

Combine multiple sweeps with identical keys, by concatenating them (first iterate over the first, then the secodnd, etc.)

All subsweeps must have the same [`parameter_names`](@Ref).

### Fields
- `subsweeps::Vector{AbstractSweep}`
"""
struct ConcatSweep{S <: AbstractSweep} <: AbstractSweep
	subsweeps::Vector{S}

	function ConcatSweep(sweeps::AbstractVector{S}) where {S <:AbstractSweep}
		if length(sweeps) < 1
			throw(ArgumentError("You need to supply something to concat!"))
		end

		allParameters = parameter_names.(sweeps)
		if !allequal(allParameters)
			throw(ArgumentError("The sweeps to be concatted must all have identical parameter names (also the same order)!"))
		end

		return new{S}(sweeps)
	end
end

length(s::ConcatSweep) = sum(length, s.subsweeps)
eltype(s::ConcatSweep) = Union{(eltype(_s) for _s in s.subsweeps)...}
parameter_names(s::ConcatSweep) = parameter_names(first(s.subsweeps))

"""
    iterate(s::ConcatSweep)
    iterate(s::ConcatSweep, I)

Subsequently iterate through the different `subsweeps`. Works like `Iterators.flatten`.
"""
iterate(s::ConcatSweep) = iterate(Iterators.flatten(s.subsweeps))
iterate(s::ConcatSweep, I) = iterate(Iterators.flatten(s.subsweeps), I)

function getindex(s::ConcatSweep, i::Integer)
    currentSubSweep = 1
    passedElements = length(s.subsweeps[currentSubSweep])
    while i > passedElements
        currentSubSweep += 1
        passedElements += length(s.subsweeps[currentSubSweep])
    end
    previouslyPassedElements = passedElements - length(s.subsweeps[currentSubSweep])
    getindex(s.subsweeps[currentSubSweep], i - previouslyPassedElements)
end

firstindex(s::ConcatSweep) = firstindex(first(s.subsweeps))
lastindex(s::ConcatSweep) = firstindex(s) + length(s) - 1

"""
    +(s1::AbstractSweep, s2::AbstractSweep)
    +(s1::AbstractSweep, s2::AbstractSweep, s3::AbstractSweep, s...)

Add sweeps by combining them in a `ZipSweep`.
"""
Base.:(+)(s1::AbstractSweep) = s1
Base.:(+)(s1::AbstractSweep, s2::AbstractSweep) = ZipSweep(s1, s2)
Base.:(+)(s1::AbstractSweep, s2::AbstractSweep, s3::AbstractSweep, s...) = ZipSweep(s1, s2, s3, s...)

"""
    *(s1::AbstractSweep, s2::AbstractSweep)
    *(s1::AbstractSweep, s2::AbstractSweep, s3::AbstractSweep, s...)

Multiply sweeps by combining them in a `ProductSweep`.
"""
Base.:(*)(s1::AbstractSweep) = s1
Base.:(*)(s1::AbstractSweep, s2::AbstractSweep) = ProductSweep(s1, s2)
Base.:(*)(s1::AbstractSweep, s2::AbstractSweep, s3::AbstractSweep, s...) = ProductSweep(s1, s2, s3, s...)

"""
    ⊕(s1::AbstractSweep, s...)

Concatenate sweeps, such that `sweep1 ⊕ sweep2` will iterate first over all elements of `sweep1`, followed by `sweep2`.

Also works with multiple sweeps and with `reduce` (e.g. `reduce(⊕, [s1, s2, s3, s4])`).

All concatenated sweeps must have the same keys/columns, _in the same order_.
"""
⊕(s1::AbstractSweep, s...) = ConcatSweep([s1, s...])

# Show as part of other objects, e.g. in vectors etc.
Base.show(io::IO, s::ZipSweep) = print(io, "(" * repr(s.s1) * " + " * repr(s.s2) * ")")
Base.show(io::IO, s::ProductSweep) = print(io, "(" * repr(s.s1) * " * " * repr(s.s2) * ")")
Base.show(io::IO, s::ConcatSweep) = print(io, "(" * join((repr(_s) for _s in s.subsweeps), " ⊕ ") * ")")

function md_string(s::AbstractSweep; maxRows=20)
    header = "| task id | $(join(map(string, parameter_names(s)), " | ")) |"
    divider = "|---|$(join(["---" for r in parameter_names(s)], "|"))|"

	make_row((task, rules)) = "| $task | $(join(map(string, values(rules)), " | ")) |"

    body = if length(s) > 0
        if length(s) > maxRows
            topHalf = iseven(maxRows - 1) ? maxRows ÷ 2 : maxRows ÷ 2 + 1
            bottomHalf = maxRows ÷ 2
            _body = join(map(make_row, Iterators.take(enumerate(s), topHalf)), '\n')
            _body *= "\n| … | $(join([" … " for r in parameter_names(s)], '|')) |\n"
            _body *= join(map(make_row, Iterators.drop(enumerate(s), length(s) - bottomHalf)), '\n')
            _body
        else
            join(map(make_row, Iterators.take(enumerate(s), maxRows)), '\n')
        end
    else length(s) == 0
        "| no tasks | $(join(["" for r in parameter_names(s)], '|')) |"
    end

	return """
    $header
    $divider
    $body
    """
end

function _show_md_string(io::IO, s::AbstractSweep)
    compactOutput = get(io, :compact, false)
    if compactOutput
        return show(io, s)
    end
    minRows = 3
    maxRows = get(io, :limit, false) ? max(minRows, first(displaysize(io))-8) : typemax(Int)
    return md_string(s; maxRows)
end

function Base.show(io::IO, ::MIME"text/plain", s::AbstractSweep)
    str = _show_md_string(io, s)
    print(io, Markdown.parse(str))
end

function Base.show(io::IO, ::MIME"text/markdown", s::AbstractSweep)
    str = _show_md_string(io, s)
    show(io, str)
end

include("serialize.jl")

end

