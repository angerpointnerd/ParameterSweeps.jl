@testitem "Serialize normal sweep" begin
    s1 = ("range", Sweep("a", 1:10))
    s2 = ("Vector{Int}", Sweep("a", [1,2,3]))
    s3 = ("Vector{Number}", Sweep("a", Number[1,2,4.3]))
    s4 = ("broadcastet Vector", Sweep("a", exp10.(1:0.1:2)))

    for (name, s) in [s1, s2, s3, s4]
        @testset "$name" begin
            @test all(s |> serialize_sweep |> deserialize_sweep .== s)
        end
    end
end

@testitem "Serialize zip sweeps" begin
    s1 = Sweep("a", 1:10)
    s2 = Sweep("b", 11:20)
    zipped = s1 + s2

    @test all(zipped |> serialize_sweep |> deserialize_sweep .== zipped)
end

@testitem "Serialize product sweeps" begin
    s1 = Sweep("a", 1:10)
    s2 = Sweep("b", 11:20)
    producted = s1 * s2

    @test all(producted |> serialize_sweep |> deserialize_sweep .== producted)
end

@testitem "Serialize concat sweeps" begin
    s1 = Sweep("a", 1:10)
    s2 = Sweep("a", 11:20)
    s3 = Sweep("a", 111:120)
    concatted = s1 ⊕ s2 ⊕ s3

    @test all(concatted |> serialize_sweep |> deserialize_sweep .== concatted)
end

@testitem "Serialize deeply nested sweeps" begin
    _radii = exp2.(-3:3:7)
	_N = 100
	_as = _radii ./ _N
	sweep1 = ⊕((
		Sweep("ode:space:innerRadius", (0.0:0.1:0.9) .* r) * (Sweep("ode:space:latticeconstant", [r / _N]) + Sweep("ode:space:radius", [r]))
		for r in _radii
	)...)

    @test all(sweep1 |> serialize_sweep |> deserialize_sweep .== sweep1)

    sweep2 = 
	Sweep("config_variables:R", exp10.(-3:1:3)) *
	Sweep("config_variables:α", [0.0; exp10.(-6:1:-2)...]) * 
	Sweep("config_variables:μ", exp10.(-4:1:1)) *
	(Sweep("config_variables:k1", [1.0, 1000.0, 1.0, 1000.0]) + Sweep("config_variables:k2", [0.0, 0.0, 1.0, 1000.0]))

    @test all(sweep2 |> serialize_sweep |> deserialize_sweep .== sweep2)
end

