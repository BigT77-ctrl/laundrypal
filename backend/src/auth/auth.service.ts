import {
  BadRequestException,
  ConflictException,
  Injectable,
  InternalServerErrorException,
  NotFoundException,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { randomBytes, scrypt, timingSafeEqual } from 'node:crypto';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { dirname, join } from 'node:path';
import { promisify } from 'node:util';
import twilio from 'twilio';

const e164PhoneNumber = /^\+[1-9]\d{7,14}$/;
const verificationCode = /^\d{4,10}$/;
const customerName = /^[\p{L}][\p{L}\s.'-]{1,79}$/u;

const scryptAsync = promisify(scrypt);

export interface CustomerProfile {
  fullName: string;
  phoneNumber: string;
  createdAt: string;
}

interface DriverAccount {
  email: string;
  salt: string;
  passwordHash: string;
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
  private readonly driversPath = join(
    process.cwd(),
    '..',
    'database',
    'drivers.json',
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
    const customers = await this.readRecords<CustomerProfile>(
      this.customersPath,
    );
    customers.push(customer);
    await this.writeRecords(this.customersPath, customers);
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

  async createDriverSession(email: string, password: string) {
    const normalizedEmail = email?.trim().toLowerCase() ?? '';
    const configuredEmail = process.env.DRIVER_EMAIL;
    const configuredPassword = process.env.DRIVER_PASSWORD;
    const isConfiguredDriver =
      !!configuredEmail &&
      !!configuredPassword &&
      this.credentialsMatch(normalizedEmail, configuredEmail.toLowerCase()) &&
      this.credentialsMatch(password, configuredPassword);

    if (
      !isConfiguredDriver &&
      !(await this.isRegisteredDriver(normalizedEmail, password))
    ) {
      throw new UnauthorizedException('Invalid driver credentials.');
    }
    return this.driverSession(normalizedEmail);
  }

  async registerDriver(email: string, password: string) {
    const normalizedEmail = email?.trim().toLowerCase() ?? '';
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizedEmail)) {
      throw new BadRequestException('Enter a valid email address.');
    }
    if (typeof password !== 'string' || password.length < 8) {
      throw new BadRequestException('password must have at least 8 characters.');
    }

    const drivers = await this.readRecords<DriverAccount>(this.driversPath);
    if (
      normalizedEmail === process.env.DRIVER_EMAIL?.toLowerCase() ||
      drivers.some((driver) => driver.email === normalizedEmail)
    ) {
      throw new ConflictException(
        'An account already exists for this email. Please sign in instead.',
      );
    }

    const salt = randomBytes(16).toString('hex');
    drivers.push({
      email: normalizedEmail,
      salt,
      passwordHash: (await this.hashPassword(password, salt)).toString('hex'),
      createdAt: new Date().toISOString(),
    });
    await this.writeRecords(this.driversPath, drivers);
    return this.driverSession(normalizedEmail);
  }

  private driverSession(email: string) {
    return {
      accessToken: this.jwtService.sign({ sub: email, email, role: 'driver' }),
      tokenType: 'Bearer',
      expiresIn: 3600,
    };
  }

  private async isRegisteredDriver(email: string, password: string) {
    const drivers = await this.readRecords<DriverAccount>(this.driversPath);
    const driver = drivers.find((candidate) => candidate.email === email);
    if (!driver || typeof password !== 'string') return false;
    return timingSafeEqual(
      await this.hashPassword(password, driver.salt),
      Buffer.from(driver.passwordHash, 'hex'),
    );
  }

  private hashPassword(password: string, salt: string): Promise<Buffer> {
    return scryptAsync(password, salt, 64) as Promise<Buffer>;
  }

  private async findCustomer(phoneNumber: string) {
    const customers = await this.readRecords<CustomerProfile>(
      this.customersPath,
    );
    return customers.find((customer) => customer.phoneNumber === phoneNumber);
  }

  private async readRecords<T>(path: string): Promise<T[]> {
    try {
      return JSON.parse(await readFile(path, 'utf8')) as T[];
    } catch (error) {
      if ((error as NodeJS.ErrnoException).code === 'ENOENT') {
        return [];
      }
      throw error;
    }
  }

  private async writeRecords<T>(path: string, records: T[]): Promise<void> {
    await mkdir(dirname(path), { recursive: true });
    await writeFile(path, `${JSON.stringify(records, null, 2)}\n`);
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
