"""API errors shared by the HTTP server, CLI and background workers."""


class ApiError(Exception):
    def __init__(self, message, status=400):
        super().__init__(message)
        self.message, self.status = message, status
