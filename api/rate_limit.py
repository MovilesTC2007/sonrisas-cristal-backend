from slowapi import Limiter
from slowapi.util import get_remote_address

# App level rate limiting (second layer behind nginx rate limit)
limiter = Limiter(key_func=get_remote_address)
