 @testitem "Constructing" begin
    s1 = Sweep(:a, [1, 2, 3])
    @test length(s1) == 3

    # Just test that this works also with ranges (anything that can be converted to a vector)
    s2 = Sweep(:b, 1:0.1:15)
end

@testitem "Iteration" begin
    s1 = Sweep(:a, [1, 2, 3])

    for (rules, i) in zip(s1, [1, 2, 3])
        @test length(rules) == 1
        for (k, v) in pairs(rules)
            @test k == :a
            @test v == i
        end
    end
end

@testitem "Sums" begin
    # These tests are not very sophisticated.
    # They mainly test that there is no error when calling the sum/product operators.
    # Errors in the resulting sweep (wrong order, ...) should become obvious in production.

    s1 = Sweep(:a, [1, 2, 3])
    s2 = Sweep(:b, ["a", "b", "c"])
    s3 = Sweep(:c, [-1.0, -2.0, -3.0])

    s_a = s1 + s2
    s_b = s1 + s2 + s3

    @test length(s_a) == 3
    @test length(s_b) == 3

    s0 = Sweep(:d, [])
    @test length(s0 + s0) == 0

    s4 = Sweep(:e, [0, 1, 2, 3, 4, 5, 6])
    @test_throws DomainError (s1 + s4)
end

@testitem "Products" begin

    s1 = Sweep(:a, [1])
    s2 = Sweep(:b, ["a", "b"])
    s3 = Sweep(:c, [-1.0, -2.0, -3.0])

    s_a = s1 * s2
    s_b = s1 * s2 * s3

    @test length(s_a) == 2
    @test length(s_b) == 6

    # An empty sweep should behave "like a zero" for multiplication
    s0 = Sweep(:d, [])
    @test length(s1 * s0) == 0
end

@testitem "Combinations" begin

    s1 = Sweep(:a, [1])
    s2 = Sweep(:b, ["a", "b"])
    s3 = Sweep(:c, [-1.0, -2.0, -3.0])
    s4 = Sweep(:d, ["1a", "2b", "3c", "4d", "5e", "6f"])

    s_a = s1 * s2 + s2
    s_b = s4 + s2 * s3

    @test length(s_a) == 2
    @test length(s_b) == 6
end

@testitem "Get sweep parameters" begin
    s1 = Sweep(:a, [1])
    s2 = Sweep(:b, ["a", "b"])
    s3 = Sweep(:c, [-1.0, -2.0, -3.0])
    s4 = Sweep(:d, ["1a", "2b", "3c", "4d", "5e", "6f"])

    @test parameter_names(s1) == (:a,)
    @test parameter_names(s2) == (:b,)
    @test parameter_names(s2 * s3) == (:b, :c)
    @test parameter_names(s3 * s2) == (:c, :b)
    @test parameter_names(s1 * s2 * s3 + s4) == (:a, :b, :c, :d)
end

@testitem "Basic Sweep" begin
    s = Sweep(:a, [1, 2, 3])

    expectedResult = collect(s)
    @test s[3] == expectedResult[3]
    @test s[1:3] == expectedResult
    @test s[[2, 3]] == expectedResult[[2, 3]]
    @test s[begin] == expectedResult[begin]
    @test s[begin:2:end] == expectedResult[begin:2:end]
    @test s[end] == expectedResult[end]
    @test_throws BoundsError s[4]
end

@testitem "Zip Sweep" begin
    s1 = Sweep(:a, 1:3)
    s2 = Sweep(:b, ["x", "y", "z"])

    s = s1 + s2

    expectedResult = collect(s)
    @test s[3] == expectedResult[3]
    @test s[1:3] == expectedResult
    @test s[[2, 3]] == expectedResult[[2, 3]]
    @test s[begin] == expectedResult[begin]
    @test s[begin:2:end] == expectedResult[begin:2:end]
    @test s[end] == expectedResult[end]
    @test_throws BoundsError s[4]
end

@testitem "Product Sweep" begin
    s1 = Sweep(:a, 1:5)
    s2 = Sweep(:b, ["x", "y", "z"])

    s = s1 * s2

    expectedResult = collect(s)
    @test s[3] == expectedResult[3]
    @test s[1:3] == expectedResult[1:3]
    @test s[[2, 3]] == expectedResult[[2, 3]]
    @test s[begin] == expectedResult[begin]
    @test s[begin:2:end] == expectedResult[begin:2:end]
    @test s[end] == expectedResult[end]
    @test_throws BoundsError s[16]
end

@testitem "Concat Sweep" begin
    s1 = Sweep(:a, 1:5)
    s2 = Sweep(:a, ["x", "y", "z"])

    s = s1 ⊕ s2

    expectedResult = collect(s)
    @test s[3] == expectedResult[3]
    @test s[1:3] == expectedResult[1:3]
    @test s[[2, 3]] == expectedResult[[2, 3]]
    @test s[begin] == expectedResult[begin]
    @test s[begin:2:end] == expectedResult[begin:2:end]
    @test s[end] == expectedResult[end]
    @test_throws BoundsError s[9]
end

@testitem "Non-1D collections work" begin
    s0 = Sweep("int", 1)
    @test collect(s0) .|> last == [1]

    s2 = Sweep("matrix entry", [1 2; 3 4])
    @test collect(s2) .|> last == [1, 3, 2, 4]
end
