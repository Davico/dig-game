--!strict
-- Rate limit that forgives network lag: on average one action per 1/rate seconds, but up to `burst`
-- actions may arrive together (hits sent evenly can reach the server bunched up). Pure: times are passed in.

export type Bucket = { rate: number, burst: number, tokens: number, at: number }

local TokenBucket = {}

-- starts full
function TokenBucket.new(rate: number, burst: number, now: number): Bucket
	return { rate = rate, burst = burst, tokens = burst, at = now }
end

-- true if the action is allowed now (and uses one token)
function TokenBucket.take(b: Bucket, now: number): boolean
	b.tokens = math.min(b.burst, b.tokens + math.max(0, now - b.at) * b.rate)
	b.at = now
	if b.tokens >= 1 then
		b.tokens -= 1
		return true
	end
	return false
end

return TokenBucket
