import socket

from fastapi import Request
from slowapi import Limiter
from slowapi.util import get_remote_address

PROXY_SERVICE = "nginx-tls"


def client_address(request: Request) -> str:
    """Return the client address, trusting X-Forwarded-For only when nginx sent it."""
    peer = get_remote_address(request)
    forwarded = request.headers.get("x-forwarded-for")
    if not forwarded:
        return peer
    try:
        # Looked up per request: nginx starts after the API and its address can change
        proxy = socket.gethostbyname(PROXY_SERVICE)
    except OSError:
        return peer
    return forwarded if peer == proxy else peer


# App level rate limiting (second layer behind nginx rate limit)
limiter = Limiter(key_func=client_address)
