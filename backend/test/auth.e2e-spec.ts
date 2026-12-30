import './test-env';
import { Test } from '@nestjs/testing';
import { INestApplication } from '@nestjs/common';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from './../src/app.module';

describe('Sign-in and dashboard (e2e)', () => {
  let app: INestApplication<App>;

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    await app.init();
  });

  afterAll(async () => {
    await app.close();
  });

  const post = (path: string, body: object) =>
    request(app.getHttpServer()).post(path).send(body);

  it('rejects the old default admin login', () =>
    post('/auth/admin/login', {
      email: 'admin@example.com',
      password: 'admin',
    }).expect(401));

  it('serves the dashboard summary to a signed-in admin', async () => {
    const login = await post('/auth/admin/login', {
      email: 'owner@example.com',
      password: 'correct-admin-password',
    }).expect(200);
    const summary = await request(app.getHttpServer())
      .get('/admin/summary')
      .set('Authorization', `Bearer ${login.body.accessToken}`)
      .expect(200);
    expect(summary.body).toMatchObject({
      totalOrders: expect.any(Number),
      activeOrders: expect.any(Number),
      revenue: expect.any(Number),
      totalRevenue: expect.any(Number),
      orders: expect.any(Array),
    });
  });

  it('only signs in drivers with the right password', async () => {
    await post('/auth/driver/login', {
      email: 'rider@example.com',
      password: 'wrong',
    }).expect(401);
    const login = await post('/auth/driver/login', {
      email: 'rider@example.com',
      password: 'correct-driver-password',
    }).expect(200);
    expect(login.body.accessToken).toEqual(expect.any(String));
  });

  it('refuses to register a driver with a weak password', () =>
    post('/auth/driver/register', {
      email: 'new@example.com',
      password: 'short',
    }).expect(400));

  it('rejects a phone number without a country code', () =>
    post('/auth/login/otp', { phoneNumber: '08012345678' }).expect(400));
});
