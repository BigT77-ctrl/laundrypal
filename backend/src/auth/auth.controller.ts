import {
  Body,
  Controller,
  HttpCode,
  Post,
  UnauthorizedException,
} from '@nestjs/common';
import { AuthService } from './auth.service';

interface PhoneNumberRequest {
  phoneNumber: string;
}

interface VerifyCodeRequest extends PhoneNumberRequest {
  code: string;
}

interface RegisterCustomerRequest extends VerifyCodeRequest {
  fullName: string;
}

interface AdminLoginRequest {
  email: string;
  password: string;
}

interface DriverLoginRequest {
  email: string;
  password: string;
}

@Controller('auth')
export class AuthController {
  constructor(private readonly authService: AuthService) {}

  @Post('otp')
  @HttpCode(202)
  async requestOtp(@Body() body: PhoneNumberRequest) {
    const phoneNumber = this.authService.normalizePhoneNumber(body.phoneNumber);
    await this.authService.requestOtp(phoneNumber);
    return { message: 'Verification code sent.' };
  }

  @Post('otp/verify')
  @HttpCode(200)
  async verifyOtp(@Body() body: VerifyCodeRequest): Promise<Record<string, any>> {
    const phoneNumber = this.authService.normalizePhoneNumber(body.phoneNumber);
    const code = this.authService.normalizeCode(body.code);
    const approved = await this.authService.verifyOtp(phoneNumber, code);

    if (!approved) {
      throw new UnauthorizedException(
        'The verification code is invalid or expired.',
      );
    }

    return this.authService.createCustomerSession({
      fullName: '',
      phoneNumber,
      createdAt: '',
    });
  }

  @Post('register/otp')
  @HttpCode(202)
  async requestRegistrationOtp(@Body() body: RegisterCustomerRequest) {
    this.authService.normalizeCustomerName(body.fullName);
    const phoneNumber = this.authService.normalizePhoneNumber(body.phoneNumber);
    await this.authService.requestRegistrationOtp(phoneNumber);
    return { message: 'Verification code sent.' };
  }

  @Post('register/verify')
  @HttpCode(201)
  async registerCustomer(@Body() body: RegisterCustomerRequest): Promise<Record<string, any>> {
    const fullName = this.authService.normalizeCustomerName(body.fullName);
    const phoneNumber = this.authService.normalizePhoneNumber(body.phoneNumber);
    const code = this.authService.normalizeCode(body.code);
    const customer = await this.authService.registerCustomer(
      fullName,
      phoneNumber,
      code,
    );
    return this.authService.createCustomerSession(customer);
  }

  @Post('login/otp')
  @HttpCode(202)
  async requestLoginOtp(@Body() body: PhoneNumberRequest) {
    const phoneNumber = this.authService.normalizePhoneNumber(body.phoneNumber);
    await this.authService.requestLoginOtp(phoneNumber);
    return { message: 'Verification code sent.' };
  }

  @Post('login/verify')
  @HttpCode(200)
  async loginCustomer(@Body() body: VerifyCodeRequest): Promise<Record<string, any>> {
    const phoneNumber = this.authService.normalizePhoneNumber(body.phoneNumber);
    const code = this.authService.normalizeCode(body.code);
    const customer = await this.authService.signInCustomer(phoneNumber, code);
    return this.authService.createCustomerSession(customer);
  }

  @Post('admin/login')
  @HttpCode(200)
  loginAdmin(@Body() body: AdminLoginRequest): Record<string, any> {
    return this.authService.createAdminSession(body.email, body.password);
  }

  @Post('driver/login')
  @HttpCode(200)
  async loginDriver(@Body() body: DriverLoginRequest): Promise<Record<string, any>> {
    return this.authService.createDriverSession(body.email, body.password);
  }

  @Post('driver/register')
  @HttpCode(201)
  async registerDriver(@Body() body: DriverLoginRequest): Promise<Record<string, any>> {
    return this.authService.registerDriver(body.email, body.password);
  }
}
