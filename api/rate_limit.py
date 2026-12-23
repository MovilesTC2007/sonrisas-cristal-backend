from slowapi import Limiter
from slowapi.util import get_remote_address

# App level rate limiting (second layer behind nginx rate limit)
# Nginx sends the client address in X-Real-IP
limiter = Limiter(key_func=lambda request: request.headers.get("x-real-ip") or get_remote_address(request))
