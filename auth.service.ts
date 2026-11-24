import {
  BadRequestException,
  ConflictException,
  Injectable,
  InternalServerErrorException,
  NotFoundException,
  UnauthorizedException,
} from ;'@nestjs/common'
import { JwtService } from '@nestjs/jwt';
import { randomBytes, scrypt, timingSafeEqual } from 'node:crypto';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { promisify } from 'node:util';
import twilio from 'twilio';

const e164PhoneNumber = /^\+[1-9]\d{7,14}$/;
const verificationCode = /^\d{4,10}$/;
const customerName = /^[\p{L}][\p{L}\s.'-]{1,79}$/u;

export interface CustomerProfile {
  fullName: string;
  phoneNumber: string;
  createdAt: string;
}

@Injectable()
export class AuthService {
  constructor(private readonly jwtService: JwtService) {}

  private readonly customersPath = join(
    process.cwd(),
    '..',
    'database',
    'customers.json',
  );

  normalizePhoneNumber(phoneNumber: string): string {
    const normalized = phoneNumber?.trim().replaceAll(' ', '');

    if (!e164PhoneNumber.test(normalized)) {
      throw new BadRequestException(
        'phoneNumber must be a valid E.164 number, for example +15551234567.',
      );
    }

    return normalized;
  }

  normalizeCode(code: string): string {
    const normalized = code?.trim();

    if (!verificationCode.test(normalized)) {
      throw new BadRequestException('code must contain 4 to 10 digits.');
    }

    return normalized;
  }

  normalizeCustomerName(fullName: string): string {
    const normalized = fullName?.trim().replace(/\s+/g, ' ');

    if (!customerName.test(normalized)) {
      throw new BadRequestException(
        'fullName must contain 2 to 80 letters and may include spaces, apostrophes, periods, or hyphens.',
      );
    }

    return normalized;
  }

  async requestOtp(phoneNumber: string): Promise<void> {
    await this.verifyService.verifications.create({
      to: phoneNumber,
      channel: 'sms',
    });
  }

  async verifyOtp(phoneNumber: string, code: string): Promise<boolean> {
    const verification = await this.verifyService.verificationChecks.create({
      to: phoneNumber,
      code,
    });

    return verification.status === 'approved';
  }

  async requestRegistrationOtp(phoneNumber: string): Promise<void> {
    if (await this.findCustomer(phoneNumber)) {
      throw new ConflictException(
        'An account already exists for this phone number. Please sign in instead.',
      );
    }
    await this.requestOtp(phoneNumber);
  }

  async registerCustomer(
    fullName: string,
    phoneNumber: string,
    code: string,
  ): Promise<CustomerProfile> {
    if (!(await this.verifyOtp(phoneNumber, code))) {
      throw new BadRequestException(
        'The verification code is invalid or expired.',
      );
    }
    if (await this.findCustomer(phoneNumber)) {
      throw new ConflictException(
        'An account already exists for this phone number. Please sign in instead.',
      );
    }

    const customer = {
      fullName,
      phoneNumber,
      createdAt: new Date().toISOString(),
    };
    const customers = await this.readCustomers();
    customers.push(customer);
    await this.writeCustomers(customers);
    return customer;
  }

  async requestLoginOtp(phoneNumber: string): Promise<void> {
    if (!(await this.findCustomer(phoneNumber))) {
      throw new NotFoundException(
        'No account was found for this phone number. Please create an account first.',
      );
    }
    await this.requestOtp(phoneNumber);
  }

  async signInCustomer(
    phoneNumber: string,
    code: string,
  ): Promise<CustomerProfile> {
    if (!(await this.verifyOtp(phoneNumber, code))) {
      throw new BadRequestException(
        'The verification code is invalid or expired.',
      );
    }
    const customer = await this.findCustomer(phoneNumber);
    if (!customer) {
      throw new NotFoundException(
        'No account was found for this phone number. Please create an account first.',
      );
    }
    return customer;
  }

  createCustomerSession(customer: CustomerProfile) {
    return {
      accessToken: this.jwtService.sign({
        sub: customer.phoneNumber,
        phoneNumber: customer.phoneNumber,
        role: 'customer',
      }),
      tokenType: 'Bearer',
      expiresIn: 3600,
      customer,
    };
  }

  createAdminSession(email: string, password: string) {
    const configuredEmail = process.env.ADMIN_EMAIL;
    const configuredPassword = process.env.ADMIN_PASSWORD;
    if (!configuredEmail || !configuredPassword) {
      throw new InternalServerErrorException(
        'Administrator authentication is not configured on this server.',
      );
    }

    const normalizedEmail = email?.trim().toLowerCase();
    if (
      !this.credentialsMatch(normalizedEmail, configuredEmail.toLowerCase()) ||
      !this.credentialsMatch(password, configuredPassword)
    ) {
      throw new UnauthorizedException('Invalid administrator credentials.');
    }

    return {
      accessToken: this.jwtService.sign({
        sub: normalizedEmail,
        email: normalizedEmail,
        role: 'admin',
      }),
      tokenType: 'Bearer',
      expiresIn: 3600,
    };
  }

  private async findCustomer(phoneNumber: string) {
    const customers = await this.readCustomers();
    return customers.find((customer) => customer.phoneNumber === phoneNumber);
  }

  private async readCustomers(): Promise<CustomerProfile[]> {
    try {
      return JSON.parse(await readFile(this.customersPath, 'utf8')) as CustomerProfile[];
    } catch (error) {
      if ((error as NodeJS.ErrnoException).code === 'ENOENT') {
        return [];
      }
      throw error;
    }
  }

  private async writeCustomers(customers: CustomerProfile[]): Promise<void> {
    await mkdir(join(process.cwd(), '..', 'database'), { recursive: true });
    await writeFile(
      this.customersPath,
      `${JSON.stringify(customers, null, 2)}\n`,
    );
  }

  private get verifyService() {
    const accountSid = process.env.TWILIO_ACCOUNT_SID;
    const authToken = process.env.TWILIO_AUTH_TOKEN;
    const verifyServiceSid = process.env.TWILIO_VERIFY_SERVICE_SID;

    if (!accountSid || !authToken || !verifyServiceSid) {
      throw new InternalServerErrorException(
        'Twilio Verify is not configured on this server.',
      );
    }

    return twilio(accountSid, authToken).verify.v2.services(verifyServiceSid);
  }

  private credentialsMatch(value: string, expected: string): boolean {
    const actual = Buffer.from(value ?? '');
    const configured = Buffer.from(expected);
    return (
      actual.length === configured.length &&
      timingSafeEqual(actual, configured)
    );
  }
}
