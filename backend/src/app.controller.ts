import { Controller, Get } from '@nestjs/common';

export class AppController {
  getHello(): string {
    return 'Welcome to LaundryPal API!';
  }

  getHealth() {
    return {
      status: 'success',
      message: 'LaundryPal backend is running',

      
      timestamp: new Date().toISOString(),
    };
  }
}

Controller()(AppController);
Get()(AppController.prototype, 'getHello', Object.getOwnPropertyDescriptor(AppController.prototype, 'getHello')!);
Get('health')(AppController.prototype, 'getHealth', Object.getOwnPropertyDescriptor(AppController.prototype, 'getHealth')!);