"""
This module introduces modular arithmetic. It has no dependencies.

The  integer `x` mod. `n` is constructed  by the function `Mod(x,n)`. If `n
isa  Int` the result is of type `Mod{UInt64}`. If `n isa BigInt` the result
is  of  type  `Mod{BigInt}`.  Since  `n`  is  not  encoded in the type, the
elements  `0` and `1` mod.  `n` cannot be constructed  from the type, which
causes  some problems for some Julia functionality (for instance `inv` on a
matrix  does  not  work).  For  prime  moduli  `p`,  the  type  `FFE{p}` in
`FiniteFields` does not have such limitations.

Example:
```julia-repl
julia> a=Mod(3,20)
Mod{UInt64}: 3₂₀

julia> a^2
Mod{UInt64}: 9₂₀

julia> inv(a) # need to be invertible mod. 20
Mod{UInt64}: 7₂₀

julia> a*inv(a)
Mod{UInt64}: 1₂₀

julia> a+2
Mod{UInt64}: 5₂₀

julia> a*2
Mod{UInt64}: 6₂₀

julia> a+1//3 # the denominator of the fraction needs to be invertible mod. 20
Mod{UInt64}: 10₂₀

julia> Integer(a) # get back an integer from a
3

julia> order(a) # multiplicative order of a
4

julia> a^4
Mod{UInt64}: 1₂₀
```
"""
module Modulo
export Mod, order

struct Mod{T}<:Number
  val::T
  n::T
  global Mod_(a::T,n::T) where T=new{T}(a,n)
end

Mod(a::Integer,n)=Mod_(typeof(unsigned(n))(mod(a,n)),unsigned(n))

Mod(a::Integer,n::BigInt)=Mod_(mod(a,n),n)

# can reduce further to modulus dividing a.n
function Mod(a::Mod,n::Integer)
# in Fact.jl we use this to go from mod. n to mod. n^2
# if !iszero(a.n%n) error(n," does not divide ",a.n) end
  Mod(a.val,n)
end

Mod(i::Rational{<:Integer},p)=Mod(numerator(i),p)/Mod(denominator(i),p)
Base.promote(a::Union{Integer,Rational{<:Integer}},b::Mod)=(Mod(a,b.n),b)
Base.promote(b::Mod,a::Union{Integer,Rational{<:Integer}})=(b,Mod(a,b.n))
#Base.promote(a,b::Mod)=(a*one(b),one(a)*b)
Base.zero(n::Mod)=Mod(0,n.n)
Base.one(n::Mod)=Mod(1,n.n)
function Base.one(T::Type{<:Mod})
 error("cannot compute one($T): does not know modulo what")
end
Base.isone(n::Mod)=isone(n.val) || isone(n.n)
Base.:(==)(x::Mod,y::Mod)=x.n==y.n && x.val==y.val
Base.:(==)(x::Mod,y::Integer)=x==Mod(y,x.n)
Base.hash(x::Mod,h::UInt)=hash((x.val,x.n),h)

function Base.:+(x::Mod, y::Mod)
  if x.n!=y.n  error("moduli") end
  res=x.val+y.val
  if res<x.val || res>=x.n res-=x.n end # res<x.val detects unsigned wraparound
  Mod_(res,x.n)
end

Base.:*(x::Mod, y::Mod)=x.n!=y.n ? error("moduli") : Mod(widemul(x.val,y.val),x.n)
Base.:-(x::Mod)=iszero(x) ? x : Mod(x.n-x.val,x.n)
Base.:-(x::Mod, y::Mod)=x+(-y)
Base.:/(x::Mod,y::Mod)=x*inv(y)
Base.:/(x::Mod,y::Number)=x*inv(Mod(y,x.n))
Base.://(x::Mod,y::Mod)=x*inv(y)
Base.://(x::Mod,y::Number)=x*inv(Mod(y,x.n))
Base.inv(x::Mod)=Mod(invmod(x.val,x.n),x.n)
function Base.:^(x::Mod,m::Integer)
  if m>=0 return Base.power_by_squaring(x,m) end
  y=inv(x)
  Base.power_by_squaring(y,-(m+1))*y
end

Base.cmp(x::Mod,y::Mod)=cmp(x.val,y.val)
Base.gcd(x::Mod,y::Mod)=Mod(gcd(x.val,y.val),x.n)
Base.isless(x::Mod,y::Mod)=cmp(x,y)==-1
Base.abs(x::Mod)=x   # needed for inv(Matrix) to work
Base.conj(x::Mod)=x  # needed for inv(Matrix) to work
(::Type{T})(x::Mod) where T<:Signed=x.val<=x.n-x.val ? T(x.val) : -T(x.n-x.val)

(::Type{T})(x::Mod) where T<:Unsigned=T(x.val)

Base.Integer(x::Mod)=Signed(x)
Base.Bool(x::Mod)=Bool(x.val)

function Base.show(io::IO, ::MIME"text/plain", x::Mod)
  if !haskey(io,:typeinfo) print(io,typeof(x),": ") end
  show(io,x)
end

const sub=Dict(zip("-0123456789,+()=aehijklmnoprstuvxβγρφχ.",
                   "₋₀₁₂₃₄₅₆₇₈₉‚₊₍₎₌ₐₑₕᵢⱼₖₗₘₙₒₚᵣₛₜᵤᵥₓᵦᵧᵨᵩᵪ̣."))

function Base.show(io::IO, m::Mod)
  if get(io,:limit,false) print(io,Integer(m),map(x->sub[x],string(m.n)))
  else print(io,"Mod(",Integer(m),",",m.n,")")
  end
end

using Primes: factor, totient
function order(x::Mod)
  d=gcd(x.val,x.n)
  if d!=1 error("$x should be invertible") end
  if isone(x) return 1 end
  res=totient(x.n)
  for p in keys(factor(res))
    while res>1 && res%p==0 && powermod(x.val,div(res,p),x.n)==1
      res=div(res,p)
    end
  end
  Int(res)
end

end
