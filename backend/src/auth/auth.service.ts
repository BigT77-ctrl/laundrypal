import { Injectable, UnauthorizedException } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';

interface Customer {
  fullName: string;
  phoneNumber: string;
  createdAt: string;
}

interface TokenResponse {
  access_token: string;
  expires_in: string;
}

@Injectable()
export class AuthService {
  private otpStorage: Map<string, { code: string; expiresAt: number }> = new Map();

  constructor(private readonly jwtService: JwtService) {}

  normalizePhoneNumber(phone: string): string {
    return phone.replace(/\D/g, '');
  }

  normalizeCode(code: string): string {
    return code.trim();
  }

  normalizeCustomerName(name: string): string {
    return name.trim();
  }

  async requestOtp(phoneNumber: string): Promise<void> {
    const code = Math.random().toString().slice(2, 8);
    this.otpStorage.set(phoneNumber, {
      code,
      expiresAt: Date.now() + 10 * 60 * 1000, // 10 minutes
    });
    console.log(`OTP for ${phoneNumber}: ${code}`);
  }

  async requestRegistrationOtp(phoneNumber: string): Promise<void> {
    await this.requestOtp(phoneNumber);
  }

  async requestLoginOtp(phoneNumber: string): Promise<void> {
    await this.requestOtp(phoneNumber);
  }

  async verifyOtp(phoneNumber: string, code: string): Promise<boolean> {
    const stored = this.otpStorage.get(phoneNumber);
    if (!stored || stored.expiresAt < Date.now()) {
      return false;
    }
    return stored.code === code;
  }

  async registerCustomer(
    fullName: string,
    phoneNumber: string,
    code: string,
  ): Promise<Customer> {
    const verified = await this.verifyOtp(phoneNumber, code);
    if (!verified) {
      throw new UnauthorizedException('Invalid or expired code');
    }
    return {
      fullName,
      phoneNumber,
      createdAt: new Date().toISOString(),
    };
  }

  async signInCustomer(phoneNumber: string, code: string): Promise<Customer> {
    const verified = await this.verifyOtp(phoneNumber, code);
    if (!verified) {
      throw new UnauthorizedException('Invalid or expired code');
    }
    return {
      fullName: 'Customer',
      phoneNumber,
      createdAt: new Date().toISOString(),
    };
  }

  createCustomerSession(customer: Customer): TokenResponse {
    const token = this.jwtService.sign({
      sub: `customer_${customer.phoneNumber}`,
      phoneNumber: customer.phoneNumber,
      name: customer.fullName,
      role: 'customer',
    });
    return {
      access_token: token,
      expires_in: '24h',
    };
  }

  createAdminSession(email: string, password: string): TokenResponse {
    // Mock admin authentication
    if (email === 'admin@example.com' && password === 'admin') {
      const token = this.jwtService.sign({
        sub: 'admin_user',
        email,
        role: 'admin',
      });
      return {
        access_token: token,
        expires_in: '24h',
      };
    }
    throw new UnauthorizedException('Invalid admin credentials');
  }

  createDriverSession(email: string, password: string): TokenResponse {
    const token = this.jwtService.sign({
      sub: `driver_${email}`,
      email,
      role: 'driver',
    });
    return {
      access_token: token,
      expires_in: '24h',
    };
  }

  async registerDriver(email: string, password: string): Promise<TokenResponse> {
    // Mock driver registration
    const token = this.jwtService.sign({
      sub: `driver_${email}`,
      email,
      role: 'driver',
    });
    return {
      access_token: token,
      expires_in: '24h',
    };
  }
}
