"""Serves a folder as https://nockerl.ai, for this machine only. Only update.sh uses it.

usage: site.py <folder> <certificate> <key>
"""
import functools
import socket
import ssl
import sys
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

folder, certificate, key = sys.argv[1:]


class Server(ThreadingHTTPServer):
    address_family = socket.AF_INET6  # takes IPv4 as well


server = Server(("::", 443), functools.partial(SimpleHTTPRequestHandler, directory=folder))
context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
context.load_cert_chain(certificate, key)
server.socket = context.wrap_socket(server.socket, server_side=True)
server.serve_forever()
