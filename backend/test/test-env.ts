// Imported before the app so modules read these values when they load.
process.env.JWT_SECRET = 'test-secret';
process.env.ADMIN_EMAIL = 'owner@example.com';
process.env.ADMIN_PASSWORD = 'correct-admin-password';
process.env.DRIVER_EMAIL = 'rider@example.com';
process.env.DRIVER_PASSWORD = 'correct-driver-password';
