/* =====================================================================================
   FurnitureERP_Dev -- 01-schema-design.sql
   STATUS : DESIGN / SCHEMA DRAFT (Phase 1). NOT EXECUTED. NOT REVIEWED ON A LIVE SQL SERVER.
   TARGET : Microsoft SQL Server 2019+ (uses datetime2, filtered indexes, SESSION_CONTEXT, RLS).
   SCOPE  : One shared multi-company database. Company isolation = CompanyId on every tenant table
            + composite foreign keys (CompanyId, ParentId) + Row-Level Security (section 7).
   RULES  : money = decimal(18,2); quantities, unit prices and costs = decimal(18,4); rates = decimal(9,4)
            or decimal(18,8); no float/real anywhere. Timestamps are UTC (datetime2(3)).
   NOTES  : * Generated mechanically from one table specification so naming and constraints are uniform.
            * Phase 2 will implement this through EF Core 10 migrations; this file is the review artefact.
            * Do NOT run this file against AllInOneERP or any other database.
   ===================================================================================== */

-- SAFETY GUARD: while this guard is active SSMS / sqlcmd will only compile the script, never execute it.
-- It must be removed deliberately (and only after explicit approval) in Phase 2.
SET NOEXEC ON;
GO

-- USE [FurnitureERP_Dev];
-- GO

-- ============================================================ 1. SCHEMAS
CREATE SCHEMA [core] AUTHORIZATION [dbo]; -- currencies, Bangladesh geography, exchange rates
GO
CREATE SCHEMA [org] AUTHORIZATION [dbo]; -- companies, business profiles, features, branches, factories, warehouses
GO
CREATE SCHEMA [sec] AUTHORIZATION [dbo]; -- users, roles, permissions, tokens
GO
CREATE SCHEMA [cat] AUTHORIZATION [dbo]; -- products, variants, units, barcodes, tax rates
GO
CREATE SCHEMA [acc] AUTHORIZATION [dbo]; -- chart of accounts, journals, periods, posting registry
GO
CREATE SCHEMA [cb] AUTHORIZATION [dbo]; -- cash, bank, fund transfers, reconciliation
GO
CREATE SCHEMA [pay] AUTHORIZATION [dbo]; -- payment methods, receipts, supplier payments
GO
CREATE SCHEMA [prc] AUTHORIZATION [dbo]; -- price lists and discounts
GO
CREATE SCHEMA [par] AUTHORIZATION [dbo]; -- customers, suppliers, dealers, KYC
GO
CREATE SCHEMA [hr] AUTHORIZATION [dbo]; -- employees, attendance, leave, payroll
GO
CREATE SCHEMA [inv] AUTHORIZATION [dbo]; -- stock ledger, balances, batches, serials, transfers, adjustments
GO
CREATE SCHEMA [proj] AUTHORIZATION [dbo]; -- interior / office-furniture projects
GO
CREATE SCHEMA [cus] AUTHORIZATION [dbo]; -- custom furniture orders
GO
CREATE SCHEMA [pos] AUTHORIZATION [dbo]; -- counters and cash register sessions
GO
CREATE SCHEMA [sal] AUTHORIZATION [dbo]; -- quotations, orders, invoices, returns, delivery, commission
GO
CREATE SCHEMA [pur] AUTHORIZATION [dbo]; -- purchase orders, receipts, bills, returns
GO
CREATE SCHEMA [exp] AUTHORIZATION [dbo]; -- expenses and other income
GO
CREATE SCHEMA [mfg] AUTHORIZATION [dbo]; -- BOM, planning, production orders, costing, wastage
GO
CREATE SCHEMA [qc] AUTHORIZATION [dbo]; -- quality control
GO
CREATE SCHEMA [ins] AUTHORIZATION [dbo]; -- installment plans, loans, schedules, collections, settlement
GO
CREATE SCHEMA [sys] AUTHORIZATION [dbo]; -- settings, numbering, audit, idempotency, attachments, backup
GO
CREATE SCHEMA [rls] AUTHORIZATION [dbo]; -- row-level security predicates
GO

-- ============================================================ 2. TABLES (columns, PK, defaults, CHECK constraints)
-- core.Currency: ISO currency master; BDT is the default base currency.
CREATE TABLE [core].[Currency] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [Code] char(3) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [NameBn] nvarchar(100) NULL,
    [Symbol] nvarchar(10) NOT NULL,
    [DecimalPlaces] tinyint NOT NULL CONSTRAINT [DF_core_Currency__DecimalPlaces] DEFAULT (2),
    [IsActive] bit NOT NULL CONSTRAINT [DF_core_Currency__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_core_Currency__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_core_Currency] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- core.GeoDivision: Bangladesh divisions (address and territory reference).
CREATE TABLE [core].[GeoDivision] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [Code] nvarchar(10) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [NameBn] nvarchar(100) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_core_GeoDivision__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_core_GeoDivision] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- core.GeoDistrict: Bangladesh districts.
CREATE TABLE [core].[GeoDistrict] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [DivisionId] bigint NOT NULL,
    [Code] nvarchar(10) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [NameBn] nvarchar(100) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_core_GeoDistrict__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_core_GeoDistrict] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- core.GeoUpazila: Upazilas / thanas.
CREATE TABLE [core].[GeoUpazila] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [DistrictId] bigint NOT NULL,
    [Code] nvarchar(10) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [NameBn] nvarchar(100) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_core_GeoUpazila__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_core_GeoUpazila] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- core.ExchangeRate: Company exchange rates for foreign-currency documents.
CREATE TABLE [core].[ExchangeRate] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [FromCurrencyId] bigint NOT NULL,
    [ToCurrencyId] bigint NOT NULL,
    [RateDate] date NOT NULL,
    [Rate] decimal(18,8) NOT NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_core_ExchangeRate__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_core_ExchangeRate] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_core_ExchangeRate__Rule1] CHECK (Rate > 0),
    CONSTRAINT [CK_core_ExchangeRate__Rule2] CHECK (FromCurrencyId <> ToCurrencyId)
);
GO

-- org.BusinessType: Global catalogue of business profiles (furniture, hardware, tiles, super shop ...).
CREATE TABLE [org].[BusinessType] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [NameBn] nvarchar(100) NULL,
    [Description] nvarchar(500) NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_org_BusinessType__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_org_BusinessType__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_org_BusinessType] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- org.Feature: Global catalogue of switchable ERP features / modules.
CREATE TABLE [org].[Feature] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [Code] nvarchar(60) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [NameBn] nvarchar(100) NULL,
    [ModuleGroup] nvarchar(50) NOT NULL,
    [Description] nvarchar(500) NULL,
    [IsCore] bit NOT NULL CONSTRAINT [DF_org_Feature__IsCore] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_org_Feature__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_org_Feature] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- org.BusinessTypeFeature: Default feature template applied when a company adopts a business type.
CREATE TABLE [org].[BusinessTypeFeature] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [BusinessTypeId] bigint NOT NULL,
    [FeatureId] bigint NOT NULL,
    [IsDefaultEnabled] bit NOT NULL CONSTRAINT [DF_org_BusinessTypeFeature__IsDefaultEnabled] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_org_BusinessTypeFeature__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_org_BusinessTypeFeature] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- org.Company: Tenant root. Every company-scoped row points here.
CREATE TABLE [org].[Company] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [Code] nvarchar(20) NOT NULL,
    [LegalName] nvarchar(200) NOT NULL,
    [TradeName] nvarchar(200) NULL,
    [NameBn] nvarchar(200) NULL,
    [BaseCurrencyId] bigint NOT NULL,
    [TimeZoneId] nvarchar(50) NOT NULL CONSTRAINT [DF_org_Company__TimeZoneId] DEFAULT ('Asia/Dhaka'),
    [DefaultLocale] nvarchar(10) NOT NULL CONSTRAINT [DF_org_Company__DefaultLocale] DEFAULT ('bn-BD'),
    [FiscalYearStartMonth] tinyint NOT NULL CONSTRAINT [DF_org_Company__FiscalYearStartMonth] DEFAULT (7),
    [Tin] nvarchar(20) NULL,
    [Bin] nvarchar(20) NULL,
    [TradeLicenseNo] nvarchar(50) NULL,
    [AddressLine] nvarchar(300) NULL,
    [DistrictId] bigint NULL,
    [Phone] nvarchar(30) NULL,
    [Email] nvarchar(150) NULL,
    [LogoPath] nvarchar(300) NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_org_Company__Status] DEFAULT ('Active'),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_org_Company__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_org_Company__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_org_Company] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_org_Company__Status] CHECK ([Status] IN ('Active','Suspended','Closed')),
    CONSTRAINT [CK_org_Company__Rule1] CHECK (FiscalYearStartMonth BETWEEN 1 AND 12)
);
GO

-- org.CompanyBusinessProfile: Business types a company operates (one primary, others optional).
CREATE TABLE [org].[CompanyBusinessProfile] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [BusinessTypeId] bigint NOT NULL,
    [IsPrimary] bit NOT NULL CONSTRAINT [DF_org_CompanyBusinessProfile__IsPrimary] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_org_CompanyBusinessProfile__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_org_CompanyBusinessProfile] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- org.CompanyFeature: Per-company feature switches and JSON configuration.
CREATE TABLE [org].[CompanyFeature] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [FeatureId] bigint NOT NULL,
    [IsEnabled] bit NOT NULL CONSTRAINT [DF_org_CompanyFeature__IsEnabled] DEFAULT (1),
    [ConfigJson] nvarchar(max) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_org_CompanyFeature__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_org_CompanyFeature] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_org_CompanyFeature__ConfigJson_Json] CHECK ([ConfigJson] IS NULL OR ISJSON([ConfigJson]) = 1)
);
GO

-- org.Branch: Head office, branch, showroom, shop, depot or office.
CREATE TABLE [org].[Branch] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(20) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [NameBn] nvarchar(150) NULL,
    [BranchType] varchar(30) NOT NULL CONSTRAINT [DF_org_Branch__BranchType] DEFAULT ('Branch'),
    [AddressLine] nvarchar(300) NULL,
    [DistrictId] bigint NULL,
    [Phone] nvarchar(30) NULL,
    [Email] nvarchar(150) NULL,
    [ManagerEmployeeId] bigint NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_org_Branch__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_org_Branch__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_org_Branch__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_org_Branch] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_org_Branch__BranchType] CHECK ([BranchType] IN ('HeadOffice','Branch','Showroom','Shop','Depot','Office'))
);
GO

-- org.Factory: Manufacturing unit / factory.
CREATE TABLE [org].[Factory] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [BranchId] bigint NULL,
    [Code] nvarchar(20) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [NameBn] nvarchar(150) NULL,
    [AddressLine] nvarchar(300) NULL,
    [ManagerEmployeeId] bigint NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_org_Factory__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_org_Factory__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_org_Factory__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_org_Factory] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- org.Warehouse: Physical or logical stock location (branch, factory or central).
CREATE TABLE [org].[Warehouse] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [BranchId] bigint NULL,
    [FactoryId] bigint NULL,
    [Code] nvarchar(20) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [NameBn] nvarchar(150) NULL,
    [WarehouseType] varchar(30) NOT NULL CONSTRAINT [DF_org_Warehouse__WarehouseType] DEFAULT ('Main'),
    [IsSellable] bit NOT NULL CONSTRAINT [DF_org_Warehouse__IsSellable] DEFAULT (0),
    [AllowNegativeStock] bit NOT NULL CONSTRAINT [DF_org_Warehouse__AllowNegativeStock] DEFAULT (0),
    [IsDefault] bit NOT NULL CONSTRAINT [DF_org_Warehouse__IsDefault] DEFAULT (0),
    [AddressLine] nvarchar(300) NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_org_Warehouse__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_org_Warehouse__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_org_Warehouse__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_org_Warehouse] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_org_Warehouse__WarehouseType] CHECK ([WarehouseType] IN ('Main','RawMaterial','WIP','FinishedGoods','Showroom','Transit','Damaged','Scrap'))
);
GO

-- sec.User: Global login identity; company access via sec.UserCompany.
CREATE TABLE [sec].[User] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [UserName] nvarchar(100) NOT NULL,
    [NormalizedUserName] nvarchar(100) NOT NULL,
    [Email] nvarchar(200) NULL,
    [PhoneNumber] nvarchar(30) NULL,
    [PasswordHash] nvarchar(500) NOT NULL,
    [SecurityStamp] nvarchar(100) NOT NULL,
    [FullName] nvarchar(150) NOT NULL,
    [FullNameBn] nvarchar(150) NULL,
    [PreferredLocale] nvarchar(10) NOT NULL CONSTRAINT [DF_sec_User__PreferredLocale] DEFAULT ('bn-BD'),
    [DefaultCompanyId] bigint NULL,
    [IsPlatformAdmin] bit NOT NULL CONSTRAINT [DF_sec_User__IsPlatformAdmin] DEFAULT (0),
    [IsActive] bit NOT NULL CONSTRAINT [DF_sec_User__IsActive] DEFAULT (1),
    [TwoFactorEnabled] bit NOT NULL CONSTRAINT [DF_sec_User__TwoFactorEnabled] DEFAULT (0),
    [AccessFailedCount] int NOT NULL CONSTRAINT [DF_sec_User__AccessFailedCount] DEFAULT (0),
    [LockoutEndAt] datetime2(3) NULL,
    [LastLoginAt] datetime2(3) NULL,
    [MustChangePassword] bit NOT NULL CONSTRAINT [DF_sec_User__MustChangePassword] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sec_User__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_sec_User__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_sec_User] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- sec.UserCompany: Membership: which companies a user may enter.
CREATE TABLE [sec].[UserCompany] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [UserId] bigint NOT NULL,
    [CompanyId] bigint NOT NULL,
    [IsDefault] bit NOT NULL CONSTRAINT [DF_sec_UserCompany__IsDefault] DEFAULT (0),
    [IsActive] bit NOT NULL CONSTRAINT [DF_sec_UserCompany__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sec_UserCompany__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_sec_UserCompany] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- sec.Role: Company role (seeded from system templates at company creation).
CREATE TABLE [sec].[Role] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(50) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [NameBn] nvarchar(100) NULL,
    [Description] nvarchar(300) NULL,
    [IsSystem] bit NOT NULL CONSTRAINT [DF_sec_Role__IsSystem] DEFAULT (0),
    [IsActive] bit NOT NULL CONSTRAINT [DF_sec_Role__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sec_Role__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_sec_Role__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_sec_Role] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- sec.Permission: Global permission catalogue, e.g. sales.invoice.create.
CREATE TABLE [sec].[Permission] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [Code] nvarchar(100) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [ModuleGroup] nvarchar(50) NOT NULL,
    [FeatureId] bigint NULL,
    [Description] nvarchar(300) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sec_Permission__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_sec_Permission] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- sec.RolePermission: Permissions granted to a role.
CREATE TABLE [sec].[RolePermission] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [RoleId] bigint NOT NULL,
    [PermissionId] bigint NOT NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sec_RolePermission__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_sec_RolePermission] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- sec.UserRole: Roles held by a user inside a company.
CREATE TABLE [sec].[UserRole] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [UserId] bigint NOT NULL,
    [RoleId] bigint NOT NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sec_UserRole__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_sec_UserRole] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- sec.UserBranchAccess: Branches a user may work in (branch-level data isolation).
CREATE TABLE [sec].[UserBranchAccess] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [UserId] bigint NOT NULL,
    [BranchId] bigint NOT NULL,
    [IsDefault] bit NOT NULL CONSTRAINT [DF_sec_UserBranchAccess__IsDefault] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sec_UserBranchAccess__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_sec_UserBranchAccess] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- sec.RefreshToken: Hashed refresh tokens with rotation and revocation.
CREATE TABLE [sec].[RefreshToken] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [UserId] bigint NOT NULL,
    [CompanyId] bigint NULL,
    [TokenHash] varchar(64) NOT NULL,
    [ExpiresAt] datetime2(3) NOT NULL,
    [RevokedAt] datetime2(3) NULL,
    [ReplacedByTokenHash] varchar(64) NULL,
    [CreatedByIp] varchar(45) NULL,
    [DeviceInfo] nvarchar(300) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sec_RefreshToken__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    CONSTRAINT [PK_sec_RefreshToken] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- sec.LoginHistory: Login attempts for security review and lockout analysis.
CREATE TABLE [sec].[LoginHistory] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [UserId] bigint NULL,
    [UserNameAttempted] nvarchar(100) NOT NULL,
    [CompanyId] bigint NULL,
    [Succeeded] bit NOT NULL,
    [FailureReason] nvarchar(100) NULL,
    [IpAddress] varchar(45) NULL,
    [UserAgent] nvarchar(300) NULL,
    [OccurredAt] datetime2(3) NOT NULL CONSTRAINT [DF_sec_LoginHistory__OccurredAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_sec_LoginHistory] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- cat.Unit: Units of measurement.
CREATE TABLE [cat].[Unit] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(20) NOT NULL,
    [Name] nvarchar(60) NOT NULL,
    [NameBn] nvarchar(60) NULL,
    [UnitType] varchar(30) NOT NULL CONSTRAINT [DF_cat_Unit__UnitType] DEFAULT ('Count'),
    [DecimalPlaces] tinyint NOT NULL CONSTRAINT [DF_cat_Unit__DecimalPlaces] DEFAULT (0),
    [IsActive] bit NOT NULL CONSTRAINT [DF_cat_Unit__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cat_Unit__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_cat_Unit__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_cat_Unit] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_cat_Unit__UnitType] CHECK ([UnitType] IN ('Count','Weight','Length','Area','Volume','Time','Other'))
);
GO

-- cat.UnitConversion: Generic unit conversion (e.g. sq ft to sq m).
CREATE TABLE [cat].[UnitConversion] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [FromUnitId] bigint NOT NULL,
    [ToUnitId] bigint NOT NULL,
    [Factor] decimal(18,8) NOT NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cat_UnitConversion__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_cat_UnitConversion] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_cat_UnitConversion__Rule1] CHECK (Factor > 0),
    CONSTRAINT [CK_cat_UnitConversion__Rule2] CHECK (FromUnitId <> ToUnitId)
);
GO

-- cat.Brand: Product brands.
CREATE TABLE [cat].[Brand] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [NameBn] nvarchar(150) NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_cat_Brand__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cat_Brand__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_cat_Brand__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_cat_Brand] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- cat.Category: Hierarchical product categories.
CREATE TABLE [cat].[Category] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ParentId] bigint NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [NameBn] nvarchar(150) NULL,
    [HierarchyPath] nvarchar(900) NULL,
    [Depth] tinyint NOT NULL CONSTRAINT [DF_cat_Category__Depth] DEFAULT (0),
    [SortOrder] int NOT NULL CONSTRAINT [DF_cat_Category__SortOrder] DEFAULT (0),
    [ImagePath] nvarchar(300) NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_cat_Category__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cat_Category__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_cat_Category__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_cat_Category] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- cat.TaxRate: VAT / supplementary duty / AIT rates.
CREATE TABLE [cat].[TaxRate] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [TaxType] varchar(30) NOT NULL CONSTRAINT [DF_cat_TaxRate__TaxType] DEFAULT ('VAT'),
    [RatePercent] decimal(9,4) NOT NULL,
    [IsInclusiveDefault] bit NOT NULL CONSTRAINT [DF_cat_TaxRate__IsInclusiveDefault] DEFAULT (0),
    [IsActive] bit NOT NULL CONSTRAINT [DF_cat_TaxRate__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cat_TaxRate__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_cat_TaxRate__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_cat_TaxRate] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_cat_TaxRate__TaxType] CHECK ([TaxType] IN ('VAT','SD','AIT','Other')),
    CONSTRAINT [CK_cat_TaxRate__Rule1] CHECK (RatePercent BETWEEN 0 AND 100)
);
GO

-- cat.Product: Product master (stock, raw material, finished, service, bundle).
CREATE TABLE [cat].[Product] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(50) NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [NameBn] nvarchar(200) NULL,
    [ProductType] varchar(30) NOT NULL CONSTRAINT [DF_cat_Product__ProductType] DEFAULT ('Stock'),
    [CategoryId] bigint NOT NULL,
    [BrandId] bigint NULL,
    [BaseUnitId] bigint NOT NULL,
    [DefaultPurchaseUnitId] bigint NULL,
    [DefaultSalesUnitId] bigint NULL,
    [TaxRateId] bigint NULL,
    [HasVariants] bit NOT NULL CONSTRAINT [DF_cat_Product__HasVariants] DEFAULT (0),
    [TrackingMode] varchar(30) NOT NULL CONSTRAINT [DF_cat_Product__TrackingMode] DEFAULT ('None'),
    [TracksExpiry] bit NOT NULL CONSTRAINT [DF_cat_Product__TracksExpiry] DEFAULT (0),
    [ShelfLifeDays] int NULL,
    [CostingMethod] varchar(30) NOT NULL CONSTRAINT [DF_cat_Product__CostingMethod] DEFAULT ('WeightedAverage'),
    [IsPurchasable] bit NOT NULL CONSTRAINT [DF_cat_Product__IsPurchasable] DEFAULT (1),
    [IsSellable] bit NOT NULL CONSTRAINT [DF_cat_Product__IsSellable] DEFAULT (1),
    [IsManufactured] bit NOT NULL CONSTRAINT [DF_cat_Product__IsManufactured] DEFAULT (0),
    [IsCustomizable] bit NOT NULL CONSTRAINT [DF_cat_Product__IsCustomizable] DEFAULT (0),
    [StandardCost] decimal(18,4) NOT NULL CONSTRAINT [DF_cat_Product__StandardCost] DEFAULT (0),
    [DefaultPurchasePrice] decimal(18,4) NOT NULL CONSTRAINT [DF_cat_Product__DefaultPurchasePrice] DEFAULT (0),
    [DefaultRetailPrice] decimal(18,4) NOT NULL CONSTRAINT [DF_cat_Product__DefaultRetailPrice] DEFAULT (0),
    [DefaultWholesalePrice] decimal(18,4) NOT NULL CONSTRAINT [DF_cat_Product__DefaultWholesalePrice] DEFAULT (0),
    [WarrantyMonths] tinyint NULL,
    [WeightKg] decimal(18,4) NULL,
    [LengthMm] decimal(18,4) NULL,
    [WidthMm] decimal(18,4) NULL,
    [HeightMm] decimal(18,4) NULL,
    [HsCode] nvarchar(20) NULL,
    [Description] nvarchar(2000) NULL,
    [ImagePath] nvarchar(300) NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_cat_Product__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cat_Product__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_cat_Product__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_cat_Product] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_cat_Product__ProductType] CHECK ([ProductType] IN ('Stock','RawMaterial','SemiFinished','FinishedGood','Consumable','Service','Bundle')),
    CONSTRAINT [CK_cat_Product__TrackingMode] CHECK ([TrackingMode] IN ('None','Batch','Serial')),
    CONSTRAINT [CK_cat_Product__CostingMethod] CHECK ([CostingMethod] IN ('WeightedAverage','FIFO','Standard')),
    CONSTRAINT [CK_cat_Product__Rule1] CHECK (TracksExpiry = 0 OR TrackingMode = 'Batch'),
    CONSTRAINT [CK_cat_Product__Rule2] CHECK (StandardCost >= 0 AND DefaultPurchasePrice >= 0)
);
GO

-- cat.ProductAttribute: Variant dimensions: size, color, model, material, finish.
CREATE TABLE [cat].[ProductAttribute] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [NameBn] nvarchar(100) NULL,
    [AttributeType] varchar(30) NOT NULL CONSTRAINT [DF_cat_ProductAttribute__AttributeType] DEFAULT ('Text'),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cat_ProductAttribute__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_cat_ProductAttribute__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_cat_ProductAttribute] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_cat_ProductAttribute__AttributeType] CHECK ([AttributeType] IN ('Text','Color','Size','Model','Material','Finish','Other'))
);
GO

-- cat.ProductAttributeValue: Allowed values of an attribute.
CREATE TABLE [cat].[ProductAttributeValue] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [AttributeId] bigint NOT NULL,
    [Value] nvarchar(100) NOT NULL,
    [ValueBn] nvarchar(100) NULL,
    [ColorHex] varchar(7) NULL,
    [SortOrder] int NOT NULL CONSTRAINT [DF_cat_ProductAttributeValue__SortOrder] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cat_ProductAttributeValue__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_cat_ProductAttributeValue__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_cat_ProductAttributeValue] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- cat.ProductVariant: Sellable / stockable SKU. Every stock-bearing product has at least one variant.
CREATE TABLE [cat].[ProductVariant] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ProductId] bigint NOT NULL,
    [Sku] nvarchar(60) NOT NULL,
    [Name] nvarchar(250) NULL,
    [IsDefault] bit NOT NULL CONSTRAINT [DF_cat_ProductVariant__IsDefault] DEFAULT (0),
    [StandardCost] decimal(18,4) NULL,
    [RetailPrice] decimal(18,4) NULL,
    [WholesalePrice] decimal(18,4) NULL,
    [WeightKg] decimal(18,4) NULL,
    [ImagePath] nvarchar(300) NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_cat_ProductVariant__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cat_ProductVariant__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_cat_ProductVariant__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_cat_ProductVariant] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- cat.ProductVariantAttribute: Attribute values that define a variant.
CREATE TABLE [cat].[ProductVariantAttribute] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [VariantId] bigint NOT NULL,
    [AttributeId] bigint NOT NULL,
    [AttributeValueId] bigint NOT NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cat_ProductVariantAttribute__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_cat_ProductVariantAttribute] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- cat.ProductUnit: Alternate units of a product with conversion to base unit.
CREATE TABLE [cat].[ProductUnit] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ProductId] bigint NOT NULL,
    [UnitId] bigint NOT NULL,
    [ConversionToBase] decimal(18,8) NOT NULL,
    [IsPurchaseUnit] bit NOT NULL CONSTRAINT [DF_cat_ProductUnit__IsPurchaseUnit] DEFAULT (0),
    [IsSalesUnit] bit NOT NULL CONSTRAINT [DF_cat_ProductUnit__IsSalesUnit] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cat_ProductUnit__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_cat_ProductUnit__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_cat_ProductUnit] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_cat_ProductUnit__Rule1] CHECK (ConversionToBase > 0)
);
GO

-- cat.ProductBarcode: Barcodes per variant / unit.
CREATE TABLE [cat].[ProductBarcode] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [VariantId] bigint NOT NULL,
    [ProductUnitId] bigint NULL,
    [Barcode] nvarchar(64) NOT NULL,
    [BarcodeType] varchar(30) NOT NULL CONSTRAINT [DF_cat_ProductBarcode__BarcodeType] DEFAULT ('Code128'),
    [IsPrimary] bit NOT NULL CONSTRAINT [DF_cat_ProductBarcode__IsPrimary] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cat_ProductBarcode__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_cat_ProductBarcode__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_cat_ProductBarcode] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_cat_ProductBarcode__BarcodeType] CHECK ([BarcodeType] IN ('EAN13','EAN8','UPCA','Code128','QR','Internal'))
);
GO

-- acc.FiscalYear: Fiscal years.
CREATE TABLE [acc].[FiscalYear] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Name] nvarchar(50) NOT NULL,
    [StartDate] date NOT NULL,
    [EndDate] date NOT NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_acc_FiscalYear__Status] DEFAULT ('Open'),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_acc_FiscalYear__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_acc_FiscalYear__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_acc_FiscalYear] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_acc_FiscalYear__Status] CHECK ([Status] IN ('Open','Closed','Locked')),
    CONSTRAINT [CK_acc_FiscalYear__Rule1] CHECK (EndDate > StartDate)
);
GO

-- acc.FiscalPeriod: Monthly posting periods; closed periods reject postings.
CREATE TABLE [acc].[FiscalPeriod] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [FiscalYearId] bigint NOT NULL,
    [PeriodNo] tinyint NOT NULL,
    [Name] nvarchar(50) NOT NULL,
    [StartDate] date NOT NULL,
    [EndDate] date NOT NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_acc_FiscalPeriod__Status] DEFAULT ('Open'),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_acc_FiscalPeriod__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_acc_FiscalPeriod] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_acc_FiscalPeriod__Status] CHECK ([Status] IN ('Open','Closed','Locked')),
    CONSTRAINT [CK_acc_FiscalPeriod__Rule1] CHECK (EndDate >= StartDate)
);
GO

-- acc.Account: Chart of accounts (hierarchical, postable leaves).
CREATE TABLE [acc].[Account] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ParentId] bigint NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [NameBn] nvarchar(200) NULL,
    [AccountClass] varchar(30) NOT NULL,
    [AccountSubType] nvarchar(40) NOT NULL CONSTRAINT [DF_acc_Account__AccountSubType] DEFAULT ('Other'),
    [NormalBalance] varchar(30) NOT NULL,
    [IsPostable] bit NOT NULL CONSTRAINT [DF_acc_Account__IsPostable] DEFAULT (1),
    [ControlType] varchar(30) NOT NULL CONSTRAINT [DF_acc_Account__ControlType] DEFAULT ('None'),
    [CurrencyId] bigint NULL,
    [IsSystem] bit NOT NULL CONSTRAINT [DF_acc_Account__IsSystem] DEFAULT (0),
    [IsActive] bit NOT NULL CONSTRAINT [DF_acc_Account__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_acc_Account__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_acc_Account__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_acc_Account] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_acc_Account__AccountClass] CHECK ([AccountClass] IN ('Asset','Liability','Equity','Revenue','Expense')),
    CONSTRAINT [CK_acc_Account__NormalBalance] CHECK ([NormalBalance] IN ('Debit','Credit')),
    CONSTRAINT [CK_acc_Account__ControlType] CHECK ([ControlType] IN ('None','Customer','Supplier','Inventory','Loan','Employee','Bank'))
);
GO

-- acc.CostCenter: Cost / profit centre dimension.
CREATE TABLE [acc].[CostCenter] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ParentId] bigint NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_acc_CostCenter__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_acc_CostCenter__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_acc_CostCenter__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_acc_CostCenter] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- acc.AccountMapping: Automatic-posting account map: event + optional branch/category/payment method.
CREATE TABLE [acc].[AccountMapping] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [EventCode] nvarchar(80) NOT NULL,
    [BranchId] bigint NULL,
    [CategoryId] bigint NULL,
    [PaymentMethodId] bigint NULL,
    [AccountId] bigint NOT NULL,
    [Notes] nvarchar(300) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_acc_AccountMapping__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_acc_AccountMapping__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_acc_AccountMapping] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- acc.JournalEntry: Double-entry journal header. Posted entries are immutable; corrections use reversals.
CREATE TABLE [acc].[JournalEntry] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [EntryNo] nvarchar(30) NOT NULL,
    [BranchId] bigint NULL,
    [EntryDate] date NOT NULL,
    [FiscalPeriodId] bigint NOT NULL,
    [JournalType] varchar(30) NOT NULL,
    [Description] nvarchar(500) NULL,
    [SourceType] nvarchar(40) NULL,
    [SourceId] bigint NULL,
    [PostingKey] nvarchar(120) NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_acc_JournalEntry__Status] DEFAULT ('Draft'),
    [CurrencyId] bigint NOT NULL,
    [ExchangeRate] decimal(18,8) NOT NULL CONSTRAINT [DF_acc_JournalEntry__ExchangeRate] DEFAULT (1),
    [TotalDebit] decimal(18,2) NOT NULL CONSTRAINT [DF_acc_JournalEntry__TotalDebit] DEFAULT (0),
    [TotalCredit] decimal(18,2) NOT NULL CONSTRAINT [DF_acc_JournalEntry__TotalCredit] DEFAULT (0),
    [ReversalOfEntryId] bigint NULL,
    [ReversedByEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [IsSystemGenerated] bit NOT NULL CONSTRAINT [DF_acc_JournalEntry__IsSystemGenerated] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_acc_JournalEntry__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_acc_JournalEntry] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_acc_JournalEntry__JournalType] CHECK ([JournalType] IN ('General','Sales','Purchase','Receipt','Payment','Inventory','Production','Loan','Installment','Payroll','Expense','Income','Transfer','Opening','Adjustment','Reversal')),
    CONSTRAINT [CK_acc_JournalEntry__Status] CHECK ([Status] IN ('Draft','Posted','Reversed')),
    CONSTRAINT [CK_acc_JournalEntry__Rule1] CHECK (TotalDebit = TotalCredit AND TotalDebit >= 0),
    CONSTRAINT [CK_acc_JournalEntry__Rule2] CHECK (Status = 'Draft' OR (TotalDebit > 0 AND PostedAt IS NOT NULL))
);
GO

-- acc.JournalLine: Journal lines with sub-ledger and dimension columns.
CREATE TABLE [acc].[JournalLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [JournalEntryId] bigint NOT NULL,
    [LineNo] int NOT NULL,
    [EntryDate] date NOT NULL,
    [AccountId] bigint NOT NULL,
    [BranchId] bigint NULL,
    [CostCenterId] bigint NULL,
    [ProjectId] bigint NULL,
    [CustomerId] bigint NULL,
    [SupplierId] bigint NULL,
    [EmployeeId] bigint NULL,
    [Debit] decimal(18,2) NOT NULL CONSTRAINT [DF_acc_JournalLine__Debit] DEFAULT (0),
    [Credit] decimal(18,2) NOT NULL CONSTRAINT [DF_acc_JournalLine__Credit] DEFAULT (0),
    [Description] nvarchar(300) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_acc_JournalLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    CONSTRAINT [PK_acc_JournalLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_acc_JournalLine__Rule1] CHECK (Debit >= 0 AND Credit >= 0),
    CONSTRAINT [CK_acc_JournalLine__Rule2] CHECK (Debit = 0 OR Credit = 0),
    CONSTRAINT [CK_acc_JournalLine__Rule3] CHECK (Debit + Credit > 0)
);
GO

-- acc.PostingLog: Registry of every automatic posting attempt (duplicate guard and retry audit).
CREATE TABLE [acc].[PostingLog] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [PostingKey] nvarchar(120) NOT NULL,
    [SourceType] nvarchar(40) NOT NULL,
    [SourceId] bigint NOT NULL,
    [PostingAction] nvarchar(40) NOT NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_acc_PostingLog__Status] DEFAULT ('Pending'),
    [JournalEntryId] bigint NULL,
    [AttemptCount] int NOT NULL CONSTRAINT [DF_acc_PostingLog__AttemptCount] DEFAULT (1),
    [ErrorMessage] nvarchar(1000) NULL,
    [CompletedAt] datetime2(3) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_acc_PostingLog__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    CONSTRAINT [PK_acc_PostingLog] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_acc_PostingLog__Status] CHECK ([Status] IN ('Pending','Succeeded','Failed','Skipped'))
);
GO

-- acc.AccountPeriodBalance: Rebuildable per-period balance cache for fast trial balance.
CREATE TABLE [acc].[AccountPeriodBalance] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [FiscalPeriodId] bigint NOT NULL,
    [AccountId] bigint NOT NULL,
    [BranchId] bigint NULL,
    [DebitTotal] decimal(18,2) NOT NULL CONSTRAINT [DF_acc_AccountPeriodBalance__DebitTotal] DEFAULT (0),
    [CreditTotal] decimal(18,2) NOT NULL CONSTRAINT [DF_acc_AccountPeriodBalance__CreditTotal] DEFAULT (0),
    [ClosingBalance] decimal(18,2) NOT NULL CONSTRAINT [DF_acc_AccountPeriodBalance__ClosingBalance] DEFAULT (0),
    [RowVersion] rowversion,
    CONSTRAINT [PK_acc_AccountPeriodBalance] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- cb.CashBankAccount: Cash drawers, bank accounts and mobile wallets, each tied to a ledger account.
CREATE TABLE [cb].[CashBankAccount] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [AccountType] varchar(30) NOT NULL CONSTRAINT [DF_cb_CashBankAccount__AccountType] DEFAULT ('Cash'),
    [BranchId] bigint NULL,
    [LedgerAccountId] bigint NOT NULL,
    [CurrencyId] bigint NOT NULL,
    [BankName] nvarchar(150) NULL,
    [BankBranchName] nvarchar(150) NULL,
    [AccountNumber] nvarchar(60) NULL,
    [RoutingNumber] nvarchar(20) NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_cb_CashBankAccount__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cb_CashBankAccount__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_cb_CashBankAccount__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_cb_CashBankAccount] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_cb_CashBankAccount__AccountType] CHECK ([AccountType] IN ('Cash','Bank','MobileWallet'))
);
GO

-- pay.PaymentMethod: Cash, bank, cheque, card, bKash/Nagad/Rocket etc.
CREATE TABLE [pay].[PaymentMethod] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [NameBn] nvarchar(100) NULL,
    [MethodType] varchar(30) NOT NULL CONSTRAINT [DF_pay_PaymentMethod__MethodType] DEFAULT ('Cash'),
    [DefaultCashBankAccountId] bigint NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_pay_PaymentMethod__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_pay_PaymentMethod__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_pay_PaymentMethod__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_pay_PaymentMethod] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_pay_PaymentMethod__MethodType] CHECK ([MethodType] IN ('Cash','Bank','Cheque','Card','MobileBanking','Other'))
);
GO

-- cb.FundTransfer: Transfers between cash/bank accounts (deposit, withdrawal, wallet cash-out).
CREATE TABLE [cb].[FundTransfer] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [TransferNo] nvarchar(30) NOT NULL,
    [TransferDate] date NOT NULL,
    [FromAccountId] bigint NOT NULL,
    [ToAccountId] bigint NOT NULL,
    [Amount] decimal(18,2) NOT NULL,
    [Reference] nvarchar(100) NULL,
    [Notes] nvarchar(300) NULL,
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_cb_FundTransfer__PostingStatus] DEFAULT ('NotPosted'),
    [JournalEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cb_FundTransfer__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_cb_FundTransfer__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_cb_FundTransfer] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_cb_FundTransfer__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_cb_FundTransfer__Rule1] CHECK (FromAccountId <> ToAccountId),
    CONSTRAINT [CK_cb_FundTransfer__Rule2] CHECK (Amount > 0)
);
GO

-- cb.BankReconciliation: Bank statement reconciliation header.
CREATE TABLE [cb].[BankReconciliation] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [CashBankAccountId] bigint NOT NULL,
    [StatementDate] date NOT NULL,
    [StatementBalance] decimal(18,2) NOT NULL,
    [BookBalance] decimal(18,2) NOT NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_cb_BankReconciliation__Status] DEFAULT ('Draft'),
    [CompletedBy] bigint NULL,
    [CompletedAt] datetime2(3) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cb_BankReconciliation__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_cb_BankReconciliation__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_cb_BankReconciliation] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_cb_BankReconciliation__Status] CHECK ([Status] IN ('Draft','Completed'))
);
GO

-- cb.BankReconciliationItem: Ledger lines cleared in a reconciliation.
CREATE TABLE [cb].[BankReconciliationItem] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ReconciliationId] bigint NOT NULL,
    [JournalLineId] bigint NOT NULL,
    [ClearedDate] date NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cb_BankReconciliationItem__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_cb_BankReconciliationItem] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- prc.PriceList: Retail / wholesale / dealer / project price lists.
CREATE TABLE [prc].[PriceList] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [PriceListType] varchar(30) NOT NULL CONSTRAINT [DF_prc_PriceList__PriceListType] DEFAULT ('Retail'),
    [CurrencyId] bigint NOT NULL,
    [BranchId] bigint NULL,
    [IsTaxInclusive] bit NOT NULL CONSTRAINT [DF_prc_PriceList__IsTaxInclusive] DEFAULT (0),
    [ValidFrom] date NULL,
    [ValidTo] date NULL,
    [IsDefault] bit NOT NULL CONSTRAINT [DF_prc_PriceList__IsDefault] DEFAULT (0),
    [IsActive] bit NOT NULL CONSTRAINT [DF_prc_PriceList__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_prc_PriceList__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_prc_PriceList__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_prc_PriceList] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_prc_PriceList__PriceListType] CHECK ([PriceListType] IN ('Retail','Wholesale','Dealer','Distributor','Project','Custom')),
    CONSTRAINT [CK_prc_PriceList__Rule1] CHECK (ValidTo IS NULL OR ValidFrom IS NULL OR ValidTo >= ValidFrom)
);
GO

-- prc.PriceListItem: Quantity-break prices per variant and unit.
CREATE TABLE [prc].[PriceListItem] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [PriceListId] bigint NOT NULL,
    [VariantId] bigint NOT NULL,
    [UnitId] bigint NOT NULL,
    [MinQty] decimal(18,4) NOT NULL CONSTRAINT [DF_prc_PriceListItem__MinQty] DEFAULT (1),
    [Price] decimal(18,4) NOT NULL,
    [ValidFrom] date NULL,
    [ValidTo] date NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_prc_PriceListItem__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_prc_PriceListItem] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_prc_PriceListItem__Rule1] CHECK (Price >= 0 AND MinQty > 0)
);
GO

-- prc.DiscountRule: Configurable discounts by invoice, product, category, brand or customer.
CREATE TABLE [prc].[DiscountRule] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [DiscountType] varchar(30) NOT NULL CONSTRAINT [DF_prc_DiscountRule__DiscountType] DEFAULT ('Percent'),
    [Value] decimal(18,4) NOT NULL,
    [ScopeType] varchar(30) NOT NULL CONSTRAINT [DF_prc_DiscountRule__ScopeType] DEFAULT ('Invoice'),
    [ScopeEntityId] bigint NULL,
    [MinQty] decimal(18,4) NULL,
    [MinAmount] decimal(18,2) NULL,
    [MaxDiscountAmount] decimal(18,2) NULL,
    [Priority] int NOT NULL CONSTRAINT [DF_prc_DiscountRule__Priority] DEFAULT (100),
    [IsStackable] bit NOT NULL CONSTRAINT [DF_prc_DiscountRule__IsStackable] DEFAULT (0),
    [RequiresApproval] bit NOT NULL CONSTRAINT [DF_prc_DiscountRule__RequiresApproval] DEFAULT (0),
    [ValidFrom] date NULL,
    [ValidTo] date NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_prc_DiscountRule__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_prc_DiscountRule__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_prc_DiscountRule__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_prc_DiscountRule] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_prc_DiscountRule__DiscountType] CHECK ([DiscountType] IN ('Percent','Amount')),
    CONSTRAINT [CK_prc_DiscountRule__ScopeType] CHECK ([ScopeType] IN ('Invoice','Product','Category','Brand','CustomerGroup','Customer')),
    CONSTRAINT [CK_prc_DiscountRule__Rule1] CHECK (Value >= 0),
    CONSTRAINT [CK_prc_DiscountRule__Rule2] CHECK (DiscountType <> 'Percent' OR Value <= 100)
);
GO

-- par.CustomerGroup: Customer segmentation with default price list and credit terms.
CREATE TABLE [par].[CustomerGroup] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [NameBn] nvarchar(100) NULL,
    [DefaultPriceListId] bigint NULL,
    [DefaultCreditLimit] decimal(18,2) NOT NULL CONSTRAINT [DF_par_CustomerGroup__DefaultCreditLimit] DEFAULT (0),
    [DefaultCreditDays] int NOT NULL CONSTRAINT [DF_par_CustomerGroup__DefaultCreditDays] DEFAULT (0),
    [IsActive] bit NOT NULL CONSTRAINT [DF_par_CustomerGroup__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_par_CustomerGroup__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_par_CustomerGroup__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_par_CustomerGroup] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- par.SalesTerritory: Sales territories / areas for dealers and salespeople.
CREATE TABLE [par].[SalesTerritory] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ParentId] bigint NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [NameBn] nvarchar(100) NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_par_SalesTerritory__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_par_SalesTerritory__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_par_SalesTerritory__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_par_SalesTerritory] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- par.Customer: Customers: retail, wholesale, dealer, distributor, corporate, project.
CREATE TABLE [par].[Customer] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [NameBn] nvarchar(200) NULL,
    [CustomerType] varchar(30) NOT NULL CONSTRAINT [DF_par_Customer__CustomerType] DEFAULT ('Retail'),
    [CustomerGroupId] bigint NULL,
    [ContactPerson] nvarchar(150) NULL,
    [Phone] nvarchar(30) NULL,
    [Mobile] nvarchar(30) NULL,
    [Email] nvarchar(150) NULL,
    [Tin] nvarchar(20) NULL,
    [Bin] nvarchar(20) NULL,
    [BillingAddress] nvarchar(400) NULL,
    [DistrictId] bigint NULL,
    [UpazilaId] bigint NULL,
    [PriceListId] bigint NULL,
    [CreditLimit] decimal(18,2) NOT NULL CONSTRAINT [DF_par_Customer__CreditLimit] DEFAULT (0),
    [CreditDays] int NOT NULL CONSTRAINT [DF_par_Customer__CreditDays] DEFAULT (0),
    [AllowCreditSale] bit NOT NULL CONSTRAINT [DF_par_Customer__AllowCreditSale] DEFAULT (0),
    [ReceivableAccountId] bigint NULL,
    [SalesPersonEmployeeId] bigint NULL,
    [TerritoryId] bigint NULL,
    [IsBlocked] bit NOT NULL CONSTRAINT [DF_par_Customer__IsBlocked] DEFAULT (0),
    [BlockReason] nvarchar(300) NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_par_Customer__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_par_Customer__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_par_Customer__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_par_Customer] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_par_Customer__CustomerType] CHECK ([CustomerType] IN ('Retail','Wholesale','Dealer','Distributor','Corporate','Project','Walkin')),
    CONSTRAINT [CK_par_Customer__Rule1] CHECK (CreditLimit >= 0)
);
GO

-- par.CustomerAddress: Billing, delivery and site addresses.
CREATE TABLE [par].[CustomerAddress] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [CustomerId] bigint NOT NULL,
    [AddressType] varchar(30) NOT NULL CONSTRAINT [DF_par_CustomerAddress__AddressType] DEFAULT ('Delivery'),
    [Label] nvarchar(100) NULL,
    [ContactName] nvarchar(150) NULL,
    [Phone] nvarchar(30) NULL,
    [AddressLine] nvarchar(400) NOT NULL,
    [DistrictId] bigint NULL,
    [UpazilaId] bigint NULL,
    [PostalCode] nvarchar(10) NULL,
    [IsDefault] bit NOT NULL CONSTRAINT [DF_par_CustomerAddress__IsDefault] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_par_CustomerAddress__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_par_CustomerAddress__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_par_CustomerAddress] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_par_CustomerAddress__AddressType] CHECK ([AddressType] IN ('Billing','Delivery','Site','Permanent','Present'))
);
GO

-- par.CustomerKyc: KYC for installment customers. National ID stored encrypted + hashed for lookup.
CREATE TABLE [par].[CustomerKyc] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [CustomerId] bigint NOT NULL,
    [NationalIdEncrypted] varbinary(256) NULL,
    [NationalIdHash] varbinary(32) NULL,
    [NationalIdLast4] nvarchar(4) NULL,
    [DateOfBirth] date NULL,
    [FatherName] nvarchar(150) NULL,
    [MotherName] nvarchar(150) NULL,
    [SpouseName] nvarchar(150) NULL,
    [Occupation] nvarchar(150) NULL,
    [EmployerName] nvarchar(200) NULL,
    [MonthlyIncome] decimal(18,2) NULL,
    [PermanentAddress] nvarchar(400) NULL,
    [PresentAddress] nvarchar(400) NULL,
    [PhotoPath] nvarchar(300) NULL,
    [NidFrontPath] nvarchar(300) NULL,
    [NidBackPath] nvarchar(300) NULL,
    [KycStatus] varchar(30) NOT NULL CONSTRAINT [DF_par_CustomerKyc__KycStatus] DEFAULT ('Pending'),
    [VerifiedBy] bigint NULL,
    [VerifiedAt] datetime2(3) NULL,
    [Remarks] nvarchar(500) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_par_CustomerKyc__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_par_CustomerKyc__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_par_CustomerKyc] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_par_CustomerKyc__KycStatus] CHECK ([KycStatus] IN ('Pending','Verified','Rejected','Expired'))
);
GO

-- par.DealerProfile: Dealer / distributor agreement terms.
CREATE TABLE [par].[DealerProfile] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [CustomerId] bigint NOT NULL,
    [DealerTier] varchar(30) NOT NULL CONSTRAINT [DF_par_DealerProfile__DealerTier] DEFAULT ('Dealer'),
    [TerritoryId] bigint NULL,
    [CommissionPercent] decimal(9,4) NOT NULL CONSTRAINT [DF_par_DealerProfile__CommissionPercent] DEFAULT (0),
    [SecurityDeposit] decimal(18,2) NOT NULL CONSTRAINT [DF_par_DealerProfile__SecurityDeposit] DEFAULT (0),
    [ContractStart] date NULL,
    [ContractEnd] date NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_par_DealerProfile__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_par_DealerProfile__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_par_DealerProfile__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_par_DealerProfile] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_par_DealerProfile__DealerTier] CHECK ([DealerTier] IN ('Dealer','Distributor','SubDealer'))
);
GO

-- par.Supplier: Suppliers of materials, goods, services and contractors.
CREATE TABLE [par].[Supplier] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [NameBn] nvarchar(200) NULL,
    [SupplierType] varchar(30) NOT NULL CONSTRAINT [DF_par_Supplier__SupplierType] DEFAULT ('Product'),
    [ContactPerson] nvarchar(150) NULL,
    [Phone] nvarchar(30) NULL,
    [Mobile] nvarchar(30) NULL,
    [Email] nvarchar(150) NULL,
    [Tin] nvarchar(20) NULL,
    [Bin] nvarchar(20) NULL,
    [Address] nvarchar(400) NULL,
    [DistrictId] bigint NULL,
    [PaymentTermDays] int NOT NULL CONSTRAINT [DF_par_Supplier__PaymentTermDays] DEFAULT (0),
    [CreditLimit] decimal(18,2) NOT NULL CONSTRAINT [DF_par_Supplier__CreditLimit] DEFAULT (0),
    [PayableAccountId] bigint NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_par_Supplier__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_par_Supplier__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_par_Supplier__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_par_Supplier] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_par_Supplier__SupplierType] CHECK ([SupplierType] IN ('Material','Product','Service','Contractor','Both'))
);
GO

-- par.SupplierProduct: Supplier item catalogue and last purchase price.
CREATE TABLE [par].[SupplierProduct] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [SupplierId] bigint NOT NULL,
    [VariantId] bigint NOT NULL,
    [SupplierSku] nvarchar(60) NULL,
    [LastPurchasePrice] decimal(18,4) NULL,
    [LeadTimeDays] int NULL,
    [IsPreferred] bit NOT NULL CONSTRAINT [DF_par_SupplierProduct__IsPreferred] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_par_SupplierProduct__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_par_SupplierProduct__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_par_SupplierProduct] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- hr.Department: Departments.
CREATE TABLE [hr].[Department] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ParentId] bigint NULL,
    [Code] nvarchar(20) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [NameBn] nvarchar(150) NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_hr_Department__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_hr_Department__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_hr_Department__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_hr_Department] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- hr.Designation: Job designations.
CREATE TABLE [hr].[Designation] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(20) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [NameBn] nvarchar(150) NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_hr_Designation__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_hr_Designation__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_hr_Designation__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_hr_Designation] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- hr.Employee: Employees (also salespeople, drivers, workers, inspectors).
CREATE TABLE [hr].[Employee] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [EmployeeNo] nvarchar(30) NOT NULL,
    [FullName] nvarchar(150) NOT NULL,
    [NameBn] nvarchar(150) NULL,
    [Gender] varchar(30) NULL,
    [DateOfBirth] date NULL,
    [NationalIdEncrypted] varbinary(256) NULL,
    [NationalIdLast4] nvarchar(4) NULL,
    [Phone] nvarchar(30) NULL,
    [Email] nvarchar(150) NULL,
    [PresentAddress] nvarchar(400) NULL,
    [PermanentAddress] nvarchar(400) NULL,
    [DepartmentId] bigint NULL,
    [DesignationId] bigint NULL,
    [BranchId] bigint NULL,
    [FactoryId] bigint NULL,
    [UserId] bigint NULL,
    [JoinDate] date NOT NULL,
    [ConfirmationDate] date NULL,
    [EmploymentType] varchar(30) NOT NULL CONSTRAINT [DF_hr_Employee__EmploymentType] DEFAULT ('Permanent'),
    [SalaryBasis] varchar(30) NOT NULL CONSTRAINT [DF_hr_Employee__SalaryBasis] DEFAULT ('Monthly'),
    [BasicSalary] decimal(18,2) NOT NULL CONSTRAINT [DF_hr_Employee__BasicSalary] DEFAULT (0),
    [BankName] nvarchar(100) NULL,
    [BankAccountNo] nvarchar(50) NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_hr_Employee__Status] DEFAULT ('Active'),
    [SeparationDate] date NULL,
    [IsSalesPerson] bit NOT NULL CONSTRAINT [DF_hr_Employee__IsSalesPerson] DEFAULT (0),
    [IsActive] bit NOT NULL CONSTRAINT [DF_hr_Employee__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_hr_Employee__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_hr_Employee__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_hr_Employee] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_hr_Employee__Gender] CHECK ([Gender] IN ('Male','Female','Other')),
    CONSTRAINT [CK_hr_Employee__EmploymentType] CHECK ([EmploymentType] IN ('Permanent','Probation','Contract','DailyWage','PieceRate')),
    CONSTRAINT [CK_hr_Employee__SalaryBasis] CHECK ([SalaryBasis] IN ('Monthly','Daily','Hourly','PieceRate')),
    CONSTRAINT [CK_hr_Employee__Status] CHECK ([Status] IN ('Active','OnLeave','Resigned','Terminated'))
);
GO

-- hr.SalaryComponent: Allowances and deductions.
CREATE TABLE [hr].[SalaryComponent] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [ComponentType] varchar(30) NOT NULL,
    [CalcType] varchar(30) NOT NULL CONSTRAINT [DF_hr_SalaryComponent__CalcType] DEFAULT ('Fixed'),
    [DefaultValue] decimal(18,4) NOT NULL CONSTRAINT [DF_hr_SalaryComponent__DefaultValue] DEFAULT (0),
    [IsTaxable] bit NOT NULL CONSTRAINT [DF_hr_SalaryComponent__IsTaxable] DEFAULT (0),
    [ExpenseAccountId] bigint NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_hr_SalaryComponent__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_hr_SalaryComponent__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_hr_SalaryComponent__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_hr_SalaryComponent] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_hr_SalaryComponent__ComponentType] CHECK ([ComponentType] IN ('Earning','Deduction')),
    CONSTRAINT [CK_hr_SalaryComponent__CalcType] CHECK ([CalcType] IN ('Fixed','PercentOfBasic'))
);
GO

-- hr.EmployeeSalaryComponent: Salary structure per employee.
CREATE TABLE [hr].[EmployeeSalaryComponent] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [EmployeeId] bigint NOT NULL,
    [SalaryComponentId] bigint NOT NULL,
    [Amount] decimal(18,2) NOT NULL,
    [EffectiveFrom] date NOT NULL,
    [EffectiveTo] date NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_hr_EmployeeSalaryComponent__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_hr_EmployeeSalaryComponent] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- hr.Attendance: Daily attendance (manual, device or import).
CREATE TABLE [hr].[Attendance] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [EmployeeId] bigint NOT NULL,
    [AttendanceDate] date NOT NULL,
    [InAt] datetime2(3) NULL,
    [OutAt] datetime2(3) NULL,
    [WorkedMinutes] int NOT NULL CONSTRAINT [DF_hr_Attendance__WorkedMinutes] DEFAULT (0),
    [OvertimeMinutes] int NOT NULL CONSTRAINT [DF_hr_Attendance__OvertimeMinutes] DEFAULT (0),
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_hr_Attendance__Status] DEFAULT ('Present'),
    [Source] varchar(30) NOT NULL CONSTRAINT [DF_hr_Attendance__Source] DEFAULT ('Manual'),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_hr_Attendance__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_hr_Attendance] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_hr_Attendance__Status] CHECK ([Status] IN ('Present','Absent','Late','HalfDay','Leave','Holiday','Weekend')),
    CONSTRAINT [CK_hr_Attendance__Source] CHECK ([Source] IN ('Manual','Device','Import'))
);
GO

-- hr.LeaveType: Leave types and quotas.
CREATE TABLE [hr].[LeaveType] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(20) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [AnnualQuotaDays] decimal(18,4) NOT NULL CONSTRAINT [DF_hr_LeaveType__AnnualQuotaDays] DEFAULT (0),
    [IsPaid] bit NOT NULL CONSTRAINT [DF_hr_LeaveType__IsPaid] DEFAULT (1),
    [IsActive] bit NOT NULL CONSTRAINT [DF_hr_LeaveType__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_hr_LeaveType__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_hr_LeaveType__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_hr_LeaveType] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- hr.LeaveApplication: Leave requests.
CREATE TABLE [hr].[LeaveApplication] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [EmployeeId] bigint NOT NULL,
    [LeaveTypeId] bigint NOT NULL,
    [FromDate] date NOT NULL,
    [ToDate] date NOT NULL,
    [Days] decimal(18,4) NOT NULL,
    [Reason] nvarchar(500) NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_hr_LeaveApplication__Status] DEFAULT ('Pending'),
    [ApprovedBy] bigint NULL,
    [ApprovedAt] datetime2(3) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_hr_LeaveApplication__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_hr_LeaveApplication__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_hr_LeaveApplication] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_hr_LeaveApplication__Status] CHECK ([Status] IN ('Pending','Approved','Rejected','Cancelled')),
    CONSTRAINT [CK_hr_LeaveApplication__Rule1] CHECK (ToDate >= FromDate)
);
GO

-- hr.EmployeeAdvance: Salary advances and staff loans recovered through payroll.
CREATE TABLE [hr].[EmployeeAdvance] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [EmployeeId] bigint NOT NULL,
    [AdvanceDate] date NOT NULL,
    [Amount] decimal(18,2) NOT NULL,
    [RecoveredAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_hr_EmployeeAdvance__RecoveredAmount] DEFAULT (0),
    [MonthlyRecovery] decimal(18,2) NOT NULL CONSTRAINT [DF_hr_EmployeeAdvance__MonthlyRecovery] DEFAULT (0),
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_hr_EmployeeAdvance__Status] DEFAULT ('Open'),
    [CashBankAccountId] bigint NULL,
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_hr_EmployeeAdvance__PostingStatus] DEFAULT ('NotPosted'),
    [JournalEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_hr_EmployeeAdvance__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_hr_EmployeeAdvance__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_hr_EmployeeAdvance] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_hr_EmployeeAdvance__Status] CHECK ([Status] IN ('Open','Recovered','Cancelled')),
    CONSTRAINT [CK_hr_EmployeeAdvance__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_hr_EmployeeAdvance__Rule1] CHECK (Amount > 0 AND RecoveredAmount BETWEEN 0 AND Amount)
);
GO

-- hr.PayrollRun: Monthly payroll batch.
CREATE TABLE [hr].[PayrollRun] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [RunNo] nvarchar(30) NOT NULL,
    [BranchId] bigint NULL,
    [PeriodYear] smallint NOT NULL,
    [PeriodMonth] tinyint NOT NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_hr_PayrollRun__Status] DEFAULT ('Draft'),
    [TotalGross] decimal(18,2) NOT NULL CONSTRAINT [DF_hr_PayrollRun__TotalGross] DEFAULT (0),
    [TotalDeductions] decimal(18,2) NOT NULL CONSTRAINT [DF_hr_PayrollRun__TotalDeductions] DEFAULT (0),
    [TotalNet] decimal(18,2) NOT NULL CONSTRAINT [DF_hr_PayrollRun__TotalNet] DEFAULT (0),
    [ApprovedBy] bigint NULL,
    [ApprovedAt] datetime2(3) NULL,
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_hr_PayrollRun__PostingStatus] DEFAULT ('NotPosted'),
    [JournalEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_hr_PayrollRun__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_hr_PayrollRun__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_hr_PayrollRun] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_hr_PayrollRun__Status] CHECK ([Status] IN ('Draft','Calculated','Approved','Posted','Paid','Cancelled')),
    CONSTRAINT [CK_hr_PayrollRun__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_hr_PayrollRun__Rule1] CHECK (PeriodMonth BETWEEN 1 AND 12)
);
GO

-- hr.PayrollLine: Per-employee payroll result.
CREATE TABLE [hr].[PayrollLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [PayrollRunId] bigint NOT NULL,
    [EmployeeId] bigint NOT NULL,
    [WorkingDays] decimal(18,4) NOT NULL,
    [PaidDays] decimal(18,4) NOT NULL,
    [BasicAmount] decimal(18,2) NOT NULL,
    [AllowanceAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_hr_PayrollLine__AllowanceAmount] DEFAULT (0),
    [OvertimeAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_hr_PayrollLine__OvertimeAmount] DEFAULT (0),
    [CommissionAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_hr_PayrollLine__CommissionAmount] DEFAULT (0),
    [PieceRateAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_hr_PayrollLine__PieceRateAmount] DEFAULT (0),
    [GrossAmount] decimal(18,2) NOT NULL,
    [AdvanceDeduction] decimal(18,2) NOT NULL CONSTRAINT [DF_hr_PayrollLine__AdvanceDeduction] DEFAULT (0),
    [OtherDeduction] decimal(18,2) NOT NULL CONSTRAINT [DF_hr_PayrollLine__OtherDeduction] DEFAULT (0),
    [TotalDeduction] decimal(18,2) NOT NULL,
    [NetPay] decimal(18,2) NOT NULL,
    [PaymentStatus] varchar(30) NOT NULL CONSTRAINT [DF_hr_PayrollLine__PaymentStatus] DEFAULT ('Unpaid'),
    [PaidAt] datetime2(3) NULL,
    [PaymentMethodId] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_hr_PayrollLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_hr_PayrollLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_hr_PayrollLine__PaymentStatus] CHECK ([PaymentStatus] IN ('Unpaid','Paid')),
    CONSTRAINT [CK_hr_PayrollLine__Rule1] CHECK (NetPay = GrossAmount - TotalDeduction)
);
GO

-- hr.PayrollLineComponent: Component breakdown of a payroll line.
CREATE TABLE [hr].[PayrollLineComponent] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [PayrollLineId] bigint NOT NULL,
    [SalaryComponentId] bigint NOT NULL,
    [Amount] decimal(18,2) NOT NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_hr_PayrollLineComponent__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_hr_PayrollLineComponent] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- inv.Batch: Batch / lot with manufacture and expiry dates.
CREATE TABLE [inv].[Batch] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [VariantId] bigint NOT NULL,
    [BatchNo] nvarchar(60) NOT NULL,
    [SupplierId] bigint NULL,
    [ManufactureDate] date NULL,
    [ExpiryDate] date NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_inv_Batch__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_inv_Batch__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_inv_Batch__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_inv_Batch] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- inv.SerialNumber: Serial-tracked units (electronics, appliances) with warranty.
CREATE TABLE [inv].[SerialNumber] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [VariantId] bigint NOT NULL,
    [SerialNo] nvarchar(100) NOT NULL,
    [BatchId] bigint NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_inv_SerialNumber__Status] DEFAULT ('InStock'),
    [CurrentWarehouseId] bigint NULL,
    [WarrantyEndDate] date NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_inv_SerialNumber__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_inv_SerialNumber__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_inv_SerialNumber] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_inv_SerialNumber__Status] CHECK ([Status] IN ('InStock','Reserved','Sold','Returned','Damaged','Scrapped'))
);
GO

-- inv.StockLedger: Append-only source of truth for every stock movement.
CREATE TABLE [inv].[StockLedger] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [WarehouseId] bigint NOT NULL,
    [BranchId] bigint NULL,
    [VariantId] bigint NOT NULL,
    [BatchId] bigint NULL,
    [SerialId] bigint NULL,
    [MovementDate] datetime2(3) NOT NULL,
    [MovementType] varchar(30) NOT NULL,
    [QtyIn] decimal(18,4) NOT NULL CONSTRAINT [DF_inv_StockLedger__QtyIn] DEFAULT (0),
    [QtyOut] decimal(18,4) NOT NULL CONSTRAINT [DF_inv_StockLedger__QtyOut] DEFAULT (0),
    [EntryUnitId] bigint NOT NULL,
    [EntryQty] decimal(18,4) NOT NULL,
    [UnitCost] decimal(18,4) NOT NULL,
    [CostValue] decimal(18,4) NOT NULL,
    [SourceType] nvarchar(40) NOT NULL,
    [SourceId] bigint NOT NULL,
    [SourceLineId] bigint NULL,
    [PostingKey] nvarchar(120) NOT NULL,
    [ReversalOfLedgerId] bigint NULL,
    [Remarks] nvarchar(300) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_inv_StockLedger__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    CONSTRAINT [PK_inv_StockLedger] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_inv_StockLedger__MovementType] CHECK ([MovementType] IN ('Opening','Purchase','PurchaseReturn','Sale','SaleReturn','TransferOut','TransferIn','ProductionIssue','ProductionReturn','ProductionReceipt','Wastage','AdjustmentIn','AdjustmentOut','DeliveryIssue','Reversal')),
    CONSTRAINT [CK_inv_StockLedger__Rule1] CHECK ((QtyIn > 0 AND QtyOut = 0) OR (QtyOut > 0 AND QtyIn = 0)),
    CONSTRAINT [CK_inv_StockLedger__Rule2] CHECK (UnitCost >= 0)
);
GO

-- inv.StockBalance: Current on-hand per warehouse/variant/batch, maintained transactionally with the ledger.
CREATE TABLE [inv].[StockBalance] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [WarehouseId] bigint NOT NULL,
    [VariantId] bigint NOT NULL,
    [BatchId] bigint NULL,
    [QtyOnHand] decimal(18,4) NOT NULL CONSTRAINT [DF_inv_StockBalance__QtyOnHand] DEFAULT (0),
    [QtyReserved] decimal(18,4) NOT NULL CONSTRAINT [DF_inv_StockBalance__QtyReserved] DEFAULT (0),
    [AvgUnitCost] decimal(18,4) NOT NULL CONSTRAINT [DF_inv_StockBalance__AvgUnitCost] DEFAULT (0),
    [StockValue] decimal(18,4) NOT NULL CONSTRAINT [DF_inv_StockBalance__StockValue] DEFAULT (0),
    [LastLedgerId] bigint NULL,
    [UpdatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_inv_StockBalance__UpdatedAt] DEFAULT (SYSUTCDATETIME()),
    [RowVersion] rowversion,
    CONSTRAINT [PK_inv_StockBalance] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_inv_StockBalance__Rule1] CHECK (QtyReserved >= 0)
);
GO

-- inv.StockValuationLayer: FIFO cost layers (used when product costing method is FIFO).
CREATE TABLE [inv].[StockValuationLayer] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [WarehouseId] bigint NOT NULL,
    [VariantId] bigint NOT NULL,
    [BatchId] bigint NULL,
    [SourceLedgerId] bigint NOT NULL,
    [ReceivedAt] datetime2(3) NOT NULL,
    [OriginalQty] decimal(18,4) NOT NULL,
    [RemainingQty] decimal(18,4) NOT NULL,
    [UnitCost] decimal(18,4) NOT NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_inv_StockValuationLayer__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_inv_StockValuationLayer] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_inv_StockValuationLayer__Rule1] CHECK (RemainingQty >= 0 AND RemainingQty <= OriginalQty)
);
GO

-- inv.StockReservation: Stock reserved for sales orders, custom orders and projects.
CREATE TABLE [inv].[StockReservation] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [WarehouseId] bigint NOT NULL,
    [VariantId] bigint NOT NULL,
    [BatchId] bigint NULL,
    [Qty] decimal(18,4) NOT NULL,
    [SourceType] nvarchar(40) NOT NULL,
    [SourceId] bigint NOT NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_inv_StockReservation__Status] DEFAULT ('Active'),
    [ExpiresAt] datetime2(3) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_inv_StockReservation__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_inv_StockReservation] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_inv_StockReservation__Status] CHECK ([Status] IN ('Active','Fulfilled','Released','Expired')),
    CONSTRAINT [CK_inv_StockReservation__Rule1] CHECK (Qty > 0)
);
GO

-- inv.ReorderRule: Min / max / reorder quantity per variant and warehouse.
CREATE TABLE [inv].[ReorderRule] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [VariantId] bigint NOT NULL,
    [WarehouseId] bigint NULL,
    [MinQty] decimal(18,4) NOT NULL CONSTRAINT [DF_inv_ReorderRule__MinQty] DEFAULT (0),
    [MaxQty] decimal(18,4) NULL,
    [ReorderQty] decimal(18,4) NOT NULL CONSTRAINT [DF_inv_ReorderRule__ReorderQty] DEFAULT (0),
    [LeadTimeDays] int NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_inv_ReorderRule__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_inv_ReorderRule__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_inv_ReorderRule] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- inv.StockTransfer: Warehouse-to-warehouse transfer (optional in-transit step).
CREATE TABLE [inv].[StockTransfer] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [TransferNo] nvarchar(30) NOT NULL,
    [FromWarehouseId] bigint NOT NULL,
    [ToWarehouseId] bigint NOT NULL,
    [TransferDate] date NOT NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_inv_StockTransfer__Status] DEFAULT ('Draft'),
    [ApprovedBy] bigint NULL,
    [ApprovedAt] datetime2(3) NULL,
    [ReceivedAt] datetime2(3) NULL,
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_inv_StockTransfer__PostingStatus] DEFAULT ('NotPosted'),
    [Notes] nvarchar(500) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_inv_StockTransfer__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_inv_StockTransfer__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_inv_StockTransfer] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_inv_StockTransfer__Status] CHECK ([Status] IN ('Draft','Approved','InTransit','Received','Cancelled')),
    CONSTRAINT [CK_inv_StockTransfer__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_inv_StockTransfer__Rule1] CHECK (FromWarehouseId <> ToWarehouseId)
);
GO

-- inv.StockTransferLine: Transfer lines.
CREATE TABLE [inv].[StockTransferLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [TransferId] bigint NOT NULL,
    [LineNo] int NOT NULL,
    [VariantId] bigint NOT NULL,
    [BatchId] bigint NULL,
    [UnitId] bigint NOT NULL,
    [Qty] decimal(18,4) NOT NULL,
    [BaseQty] decimal(18,4) NOT NULL,
    [ReceivedBaseQty] decimal(18,4) NOT NULL CONSTRAINT [DF_inv_StockTransferLine__ReceivedBaseQty] DEFAULT (0),
    [UnitCost] decimal(18,4) NOT NULL CONSTRAINT [DF_inv_StockTransferLine__UnitCost] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_inv_StockTransferLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_inv_StockTransferLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_inv_StockTransferLine__Rule1] CHECK (Qty > 0 AND BaseQty > 0)
);
GO

-- inv.StockAdjustment: Stock count, damage, loss and correction adjustments.
CREATE TABLE [inv].[StockAdjustment] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [AdjustmentNo] nvarchar(30) NOT NULL,
    [WarehouseId] bigint NOT NULL,
    [AdjustmentDate] date NOT NULL,
    [AdjustmentType] varchar(30) NOT NULL CONSTRAINT [DF_inv_StockAdjustment__AdjustmentType] DEFAULT ('Count'),
    [Reason] nvarchar(300) NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_inv_StockAdjustment__Status] DEFAULT ('Draft'),
    [ApprovedBy] bigint NULL,
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_inv_StockAdjustment__PostingStatus] DEFAULT ('NotPosted'),
    [JournalEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_inv_StockAdjustment__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_inv_StockAdjustment__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_inv_StockAdjustment] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_inv_StockAdjustment__AdjustmentType] CHECK ([AdjustmentType] IN ('Count','Damage','Loss','Found','Opening','Correction')),
    CONSTRAINT [CK_inv_StockAdjustment__Status] CHECK ([Status] IN ('Draft','Approved','Posted','Cancelled','Reversed')),
    CONSTRAINT [CK_inv_StockAdjustment__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed'))
);
GO

-- inv.StockAdjustmentLine: Counted vs system quantity per line.
CREATE TABLE [inv].[StockAdjustmentLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [AdjustmentId] bigint NOT NULL,
    [LineNo] int NOT NULL,
    [VariantId] bigint NOT NULL,
    [BatchId] bigint NULL,
    [SystemQty] decimal(18,4) NOT NULL,
    [CountedQty] decimal(18,4) NOT NULL,
    [DiffQty] decimal(18,4) NOT NULL,
    [UnitCost] decimal(18,4) NOT NULL,
    [Reason] nvarchar(200) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_inv_StockAdjustmentLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_inv_StockAdjustmentLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_inv_StockAdjustmentLine__Rule1] CHECK (DiffQty = CountedQty - SystemQty)
);
GO

-- inv.LineSerial: Serial numbers attached to document lines (purchase, sale, transfer, return).
CREATE TABLE [inv].[LineSerial] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [SourceType] nvarchar(40) NOT NULL,
    [SourceLineId] bigint NOT NULL,
    [SerialId] bigint NOT NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_inv_LineSerial__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    CONSTRAINT [PK_inv_LineSerial] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- inv.StockPeriodSnapshot: Month-end closing quantity and value for valuation reports.
CREATE TABLE [inv].[StockPeriodSnapshot] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [FiscalPeriodId] bigint NOT NULL,
    [WarehouseId] bigint NOT NULL,
    [VariantId] bigint NOT NULL,
    [ClosingQty] decimal(18,4) NOT NULL,
    [ClosingValue] decimal(18,4) NOT NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_inv_StockPeriodSnapshot__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    CONSTRAINT [PK_inv_StockPeriodSnapshot] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- proj.Project: Interior / office-furniture / contract projects.
CREATE TABLE [proj].[Project] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ProjectNo] nvarchar(30) NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [ProjectType] varchar(30) NOT NULL CONSTRAINT [DF_proj_Project__ProjectType] DEFAULT ('Interior'),
    [CustomerId] bigint NOT NULL,
    [BranchId] bigint NULL,
    [SiteAddress] nvarchar(400) NULL,
    [ProjectManagerEmployeeId] bigint NULL,
    [ContractAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_proj_Project__ContractAmount] DEFAULT (0),
    [BudgetCost] decimal(18,2) NOT NULL CONSTRAINT [DF_proj_Project__BudgetCost] DEFAULT (0),
    [StartDate] date NULL,
    [EndDate] date NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_proj_Project__Status] DEFAULT ('Lead'),
    [Notes] nvarchar(1000) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_proj_Project__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_proj_Project__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_proj_Project] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_proj_Project__ProjectType] CHECK ([ProjectType] IN ('Interior','OfficeFurniture','Residential','Commercial','Other')),
    CONSTRAINT [CK_proj_Project__Status] CHECK ([Status] IN ('Lead','Quoted','Contracted','InProgress','OnHold','Completed','Cancelled'))
);
GO

-- proj.ProjectMilestone: Project phases with optional billing amount.
CREATE TABLE [proj].[ProjectMilestone] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ProjectId] bigint NOT NULL,
    [Seq] int NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [PlannedDate] date NULL,
    [CompletedDate] date NULL,
    [BillingAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_proj_ProjectMilestone__BillingAmount] DEFAULT (0),
    [SalesInvoiceId] bigint NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_proj_ProjectMilestone__Status] DEFAULT ('Pending'),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_proj_ProjectMilestone__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_proj_ProjectMilestone] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_proj_ProjectMilestone__Status] CHECK ([Status] IN ('Pending','InProgress','Completed','Billed'))
);
GO

-- cus.CustomOrder: Custom furniture order from inquiry to delivery.
CREATE TABLE [cus].[CustomOrder] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [OrderNo] nvarchar(30) NOT NULL,
    [BranchId] bigint NOT NULL,
    [CustomerId] bigint NOT NULL,
    [ProjectId] bigint NULL,
    [QuotationId] bigint NULL,
    [DesignerEmployeeId] bigint NULL,
    [SalesPersonEmployeeId] bigint NULL,
    [OrderDate] date NOT NULL,
    [Title] nvarchar(200) NOT NULL,
    [Description] nvarchar(2000) NULL,
    [DeliveryDueDate] date NULL,
    [QuotedAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_cus_CustomOrder__QuotedAmount] DEFAULT (0),
    [AdvanceRequired] decimal(18,2) NOT NULL CONSTRAINT [DF_cus_CustomOrder__AdvanceRequired] DEFAULT (0),
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_cus_CustomOrder__Status] DEFAULT ('Inquiry'),
    [ApprovedDesignRef] nvarchar(200) NULL,
    [CustomerApprovedAt] datetime2(3) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cus_CustomOrder__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_cus_CustomOrder__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_cus_CustomOrder] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_cus_CustomOrder__Status] CHECK ([Status] IN ('Inquiry','Quoted','DesignApproved','InProduction','ReadyForDelivery','Delivered','Cancelled'))
);
GO

-- cus.CustomOrderItem: Items with dimensions, material, finish and colour specification.
CREATE TABLE [cus].[CustomOrderItem] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [CustomOrderId] bigint NOT NULL,
    [LineNo] int NOT NULL,
    [Description] nvarchar(500) NOT NULL,
    [VariantId] bigint NULL,
    [BomId] bigint NULL,
    [Qty] decimal(18,4) NOT NULL,
    [UnitId] bigint NOT NULL,
    [LengthMm] decimal(18,4) NULL,
    [WidthMm] decimal(18,4) NULL,
    [HeightMm] decimal(18,4) NULL,
    [MaterialSpec] nvarchar(200) NULL,
    [FinishSpec] nvarchar(200) NULL,
    [ColorSpec] nvarchar(100) NULL,
    [UnitPrice] decimal(18,4) NOT NULL,
    [EstimatedUnitCost] decimal(18,4) NOT NULL CONSTRAINT [DF_cus_CustomOrderItem__EstimatedUnitCost] DEFAULT (0),
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_cus_CustomOrderItem__Status] DEFAULT ('Pending'),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cus_CustomOrderItem__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_cus_CustomOrderItem] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_cus_CustomOrderItem__Status] CHECK ([Status] IN ('Pending','InProduction','Completed','Cancelled')),
    CONSTRAINT [CK_cus_CustomOrderItem__Rule1] CHECK (Qty > 0)
);
GO

-- cus.CustomOrderStatusHistory: Status transitions of custom orders.
CREATE TABLE [cus].[CustomOrderStatusHistory] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [CustomOrderId] bigint NOT NULL,
    [FromStatus] nvarchar(30) NULL,
    [ToStatus] nvarchar(30) NOT NULL,
    [Note] nvarchar(500) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_cus_CustomOrderStatusHistory__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    CONSTRAINT [PK_cus_CustomOrderStatusHistory] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- pos.Counter: POS counters / registers.
CREATE TABLE [pos].[Counter] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [BranchId] bigint NOT NULL,
    [WarehouseId] bigint NOT NULL,
    [Code] nvarchar(20) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [DefaultCashBankAccountId] bigint NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_pos_Counter__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_pos_Counter__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_pos_Counter__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_pos_Counter] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- pos.CashRegisterSession: Shift open/close with cash reconciliation. One open session per counter.
CREATE TABLE [pos].[CashRegisterSession] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [CounterId] bigint NOT NULL,
    [SessionNo] nvarchar(30) NOT NULL,
    [OpenedByUserId] bigint NOT NULL,
    [OpenedAt] datetime2(3) NOT NULL,
    [OpeningCash] decimal(18,2) NOT NULL CONSTRAINT [DF_pos_CashRegisterSession__OpeningCash] DEFAULT (0),
    [ClosedByUserId] bigint NULL,
    [ClosedAt] datetime2(3) NULL,
    [ExpectedCash] decimal(18,2) NULL,
    [CountedCash] decimal(18,2) NULL,
    [CashDifference] decimal(18,2) NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_pos_CashRegisterSession__Status] DEFAULT ('Open'),
    [Notes] nvarchar(500) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_pos_CashRegisterSession__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_pos_CashRegisterSession__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_pos_CashRegisterSession] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_pos_CashRegisterSession__Status] CHECK ([Status] IN ('Open','Closed','Reconciled'))
);
GO

-- pos.CashMovement: Paid-in, paid-out and cash drops within a session.
CREATE TABLE [pos].[CashMovement] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [SessionId] bigint NOT NULL,
    [MovementType] varchar(30) NOT NULL,
    [Amount] decimal(18,2) NOT NULL,
    [Reason] nvarchar(300) NULL,
    [JournalEntryId] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_pos_CashMovement__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_pos_CashMovement] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_pos_CashMovement__MovementType] CHECK ([MovementType] IN ('PaidIn','PaidOut','Drop','Float')),
    CONSTRAINT [CK_pos_CashMovement__Rule1] CHECK (Amount > 0)
);
GO

-- sal.Quotation: Sales quotations.
CREATE TABLE [sal].[Quotation] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [QuotationNo] nvarchar(30) NOT NULL,
    [BranchId] bigint NOT NULL,
    [CustomerId] bigint NULL,
    [ProspectName] nvarchar(150) NULL,
    [ProspectPhone] nvarchar(30) NULL,
    [QuotationDate] date NOT NULL,
    [ValidUntil] date NULL,
    [PriceListId] bigint NULL,
    [SalesChannel] varchar(30) NOT NULL CONSTRAINT [DF_sal_Quotation__SalesChannel] DEFAULT ('Retail'),
    [SalesPersonEmployeeId] bigint NULL,
    [ProjectId] bigint NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_sal_Quotation__Status] DEFAULT ('Draft'),
    [Terms] nvarchar(2000) NULL,
    [SubTotal] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_Quotation__SubTotal] DEFAULT (0),
    [DiscountAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_Quotation__DiscountAmount] DEFAULT (0),
    [TaxAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_Quotation__TaxAmount] DEFAULT (0),
    [OtherCharges] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_Quotation__OtherCharges] DEFAULT (0),
    [GrandTotal] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_Quotation__GrandTotal] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sal_Quotation__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_sal_Quotation__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_sal_Quotation] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sal_Quotation__SalesChannel] CHECK ([SalesChannel] IN ('Retail','Wholesale','Dealer','Project','Custom')),
    CONSTRAINT [CK_sal_Quotation__Status] CHECK ([Status] IN ('Draft','Sent','Accepted','Rejected','Expired','Converted')),
    CONSTRAINT [CK_sal_Quotation__Rule1] CHECK (SubTotal >= 0 AND DiscountAmount >= 0 AND TaxAmount >= 0 AND GrandTotal >= 0),
    CONSTRAINT [CK_sal_Quotation__Rule2] CHECK (CustomerId IS NOT NULL OR ProspectName IS NOT NULL)
);
GO

-- sal.QuotationLine: Quotation lines.
CREATE TABLE [sal].[QuotationLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [QuotationId] bigint NOT NULL,
    [LineNo] int NOT NULL,
    [VariantId] bigint NOT NULL,
    [UnitId] bigint NOT NULL,
    [Qty] decimal(18,4) NOT NULL,
    [ConversionFactor] decimal(18,8) NOT NULL CONSTRAINT [DF_sal_QuotationLine__ConversionFactor] DEFAULT (1),
    [BaseQty] decimal(18,4) NOT NULL,
    [UnitPrice] decimal(18,4) NOT NULL,
    [DiscountPercent] decimal(9,4) NOT NULL CONSTRAINT [DF_sal_QuotationLine__DiscountPercent] DEFAULT (0),
    [DiscountAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_QuotationLine__DiscountAmount] DEFAULT (0),
    [TaxRateId] bigint NULL,
    [TaxAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_QuotationLine__TaxAmount] DEFAULT (0),
    [LineTotal] decimal(18,2) NOT NULL,
    [Description] nvarchar(300) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sal_QuotationLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_sal_QuotationLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sal_QuotationLine__Rule1] CHECK (Qty > 0 AND BaseQty > 0 AND ConversionFactor > 0),
    CONSTRAINT [CK_sal_QuotationLine__Rule2] CHECK (UnitPrice >= 0 AND LineTotal >= 0),
    CONSTRAINT [CK_sal_QuotationLine__Rule3] CHECK (DiscountPercent BETWEEN 0 AND 100)
);
GO

-- sal.SalesOrder: Sales / bulk / dealer / project orders.
CREATE TABLE [sal].[SalesOrder] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [OrderNo] nvarchar(30) NOT NULL,
    [BranchId] bigint NOT NULL,
    [CustomerId] bigint NOT NULL,
    [WarehouseId] bigint NULL,
    [QuotationId] bigint NULL,
    [CustomOrderId] bigint NULL,
    [ProjectId] bigint NULL,
    [OrderDate] date NOT NULL,
    [RequiredDate] date NULL,
    [SalesChannel] varchar(30) NOT NULL CONSTRAINT [DF_sal_SalesOrder__SalesChannel] DEFAULT ('Retail'),
    [PaymentType] varchar(30) NOT NULL CONSTRAINT [DF_sal_SalesOrder__PaymentType] DEFAULT ('Cash'),
    [SalesPersonEmployeeId] bigint NULL,
    [DeliveryAddressId] bigint NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_sal_SalesOrder__Status] DEFAULT ('Draft'),
    [AdvanceReceived] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesOrder__AdvanceReceived] DEFAULT (0),
    [Notes] nvarchar(1000) NULL,
    [SubTotal] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesOrder__SubTotal] DEFAULT (0),
    [DiscountAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesOrder__DiscountAmount] DEFAULT (0),
    [TaxAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesOrder__TaxAmount] DEFAULT (0),
    [OtherCharges] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesOrder__OtherCharges] DEFAULT (0),
    [GrandTotal] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesOrder__GrandTotal] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sal_SalesOrder__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_sal_SalesOrder__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_sal_SalesOrder] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sal_SalesOrder__SalesChannel] CHECK ([SalesChannel] IN ('Retail','Wholesale','Dealer','Bulk','Project','Custom')),
    CONSTRAINT [CK_sal_SalesOrder__PaymentType] CHECK ([PaymentType] IN ('Cash','Credit','Installment','Mixed')),
    CONSTRAINT [CK_sal_SalesOrder__Status] CHECK ([Status] IN ('Draft','Confirmed','PartiallyDelivered','Delivered','Invoiced','Closed','Cancelled')),
    CONSTRAINT [CK_sal_SalesOrder__Rule1] CHECK (SubTotal >= 0 AND DiscountAmount >= 0 AND TaxAmount >= 0 AND GrandTotal >= 0)
);
GO

-- sal.SalesOrderLine: Order lines with delivery and invoicing progress.
CREATE TABLE [sal].[SalesOrderLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [SalesOrderId] bigint NOT NULL,
    [LineNo] int NOT NULL,
    [VariantId] bigint NOT NULL,
    [UnitId] bigint NOT NULL,
    [Qty] decimal(18,4) NOT NULL,
    [ConversionFactor] decimal(18,8) NOT NULL CONSTRAINT [DF_sal_SalesOrderLine__ConversionFactor] DEFAULT (1),
    [BaseQty] decimal(18,4) NOT NULL,
    [UnitPrice] decimal(18,4) NOT NULL,
    [DiscountPercent] decimal(9,4) NOT NULL CONSTRAINT [DF_sal_SalesOrderLine__DiscountPercent] DEFAULT (0),
    [DiscountAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesOrderLine__DiscountAmount] DEFAULT (0),
    [TaxRateId] bigint NULL,
    [TaxAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesOrderLine__TaxAmount] DEFAULT (0),
    [LineTotal] decimal(18,2) NOT NULL,
    [DeliveredBaseQty] decimal(18,4) NOT NULL CONSTRAINT [DF_sal_SalesOrderLine__DeliveredBaseQty] DEFAULT (0),
    [InvoicedBaseQty] decimal(18,4) NOT NULL CONSTRAINT [DF_sal_SalesOrderLine__InvoicedBaseQty] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sal_SalesOrderLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_sal_SalesOrderLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sal_SalesOrderLine__Rule1] CHECK (Qty > 0 AND BaseQty > 0 AND ConversionFactor > 0),
    CONSTRAINT [CK_sal_SalesOrderLine__Rule2] CHECK (UnitPrice >= 0 AND LineTotal >= 0),
    CONSTRAINT [CK_sal_SalesOrderLine__Rule3] CHECK (DiscountPercent BETWEEN 0 AND 100)
);
GO

-- sal.SalesInvoice: Sales invoice for retail, POS, wholesale, dealer, project and installment sales.
CREATE TABLE [sal].[SalesInvoice] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [InvoiceNo] nvarchar(30) NOT NULL,
    [BranchId] bigint NOT NULL,
    [WarehouseId] bigint NOT NULL,
    [CustomerId] bigint NULL,
    [SalesOrderId] bigint NULL,
    [ProjectId] bigint NULL,
    [PosSessionId] bigint NULL,
    [InvoiceDate] date NOT NULL,
    [DueDate] date NULL,
    [SalesChannel] varchar(30) NOT NULL CONSTRAINT [DF_sal_SalesInvoice__SalesChannel] DEFAULT ('Retail'),
    [PaymentType] varchar(30) NOT NULL CONSTRAINT [DF_sal_SalesInvoice__PaymentType] DEFAULT ('Cash'),
    [SalesPersonEmployeeId] bigint NULL,
    [CurrencyId] bigint NOT NULL,
    [ExchangeRate] decimal(18,8) NOT NULL CONSTRAINT [DF_sal_SalesInvoice__ExchangeRate] DEFAULT (1),
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_sal_SalesInvoice__Status] DEFAULT ('Draft'),
    [DeliveryStatus] varchar(30) NOT NULL CONSTRAINT [DF_sal_SalesInvoice__DeliveryStatus] DEFAULT ('NotRequired'),
    [IdempotencyKey] nvarchar(100) NULL,
    [SubTotal] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesInvoice__SubTotal] DEFAULT (0),
    [DiscountAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesInvoice__DiscountAmount] DEFAULT (0),
    [TaxAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesInvoice__TaxAmount] DEFAULT (0),
    [OtherCharges] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesInvoice__OtherCharges] DEFAULT (0),
    [GrandTotal] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesInvoice__GrandTotal] DEFAULT (0),
    [RoundOffAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesInvoice__RoundOffAmount] DEFAULT (0),
    [PaidAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesInvoice__PaidAmount] DEFAULT (0),
    [CreditAdjustedAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesInvoice__CreditAdjustedAmount] DEFAULT (0),
    [DueAmount] AS (GrandTotal-PaidAmount-CreditAdjustedAmount) PERSISTED,
    [TotalCost] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesInvoice__TotalCost] DEFAULT (0),
    [Notes] nvarchar(1000) NULL,
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_sal_SalesInvoice__PostingStatus] DEFAULT ('NotPosted'),
    [JournalEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sal_SalesInvoice__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_sal_SalesInvoice__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_sal_SalesInvoice] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sal_SalesInvoice__SalesChannel] CHECK ([SalesChannel] IN ('Retail','Pos','Wholesale','Dealer','Project','Custom')),
    CONSTRAINT [CK_sal_SalesInvoice__PaymentType] CHECK ([PaymentType] IN ('Cash','Credit','Installment','Mixed')),
    CONSTRAINT [CK_sal_SalesInvoice__Status] CHECK ([Status] IN ('Draft','Posted','Cancelled','Reversed')),
    CONSTRAINT [CK_sal_SalesInvoice__DeliveryStatus] CHECK ([DeliveryStatus] IN ('NotRequired','Pending','Partial','Delivered')),
    CONSTRAINT [CK_sal_SalesInvoice__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_sal_SalesInvoice__Rule1] CHECK (SubTotal >= 0 AND DiscountAmount >= 0 AND TaxAmount >= 0 AND GrandTotal >= 0),
    CONSTRAINT [CK_sal_SalesInvoice__Rule2] CHECK (CustomerId IS NOT NULL OR PaymentType = 'Cash'),
    CONSTRAINT [CK_sal_SalesInvoice__Rule3] CHECK (PaidAmount >= 0 AND CreditAdjustedAmount >= 0)
);
GO

-- sal.SalesInvoiceLine: Invoice lines with cost snapshot at sale time.
CREATE TABLE [sal].[SalesInvoiceLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [SalesInvoiceId] bigint NOT NULL,
    [LineNo] int NOT NULL,
    [VariantId] bigint NOT NULL,
    [UnitId] bigint NOT NULL,
    [Qty] decimal(18,4) NOT NULL,
    [ConversionFactor] decimal(18,8) NOT NULL CONSTRAINT [DF_sal_SalesInvoiceLine__ConversionFactor] DEFAULT (1),
    [BaseQty] decimal(18,4) NOT NULL,
    [UnitPrice] decimal(18,4) NOT NULL,
    [DiscountPercent] decimal(9,4) NOT NULL CONSTRAINT [DF_sal_SalesInvoiceLine__DiscountPercent] DEFAULT (0),
    [DiscountAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesInvoiceLine__DiscountAmount] DEFAULT (0),
    [TaxRateId] bigint NULL,
    [TaxAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesInvoiceLine__TaxAmount] DEFAULT (0),
    [LineTotal] decimal(18,2) NOT NULL,
    [SalesOrderLineId] bigint NULL,
    [BatchId] bigint NULL,
    [UnitCost] decimal(18,4) NOT NULL CONSTRAINT [DF_sal_SalesInvoiceLine__UnitCost] DEFAULT (0),
    [ReturnedBaseQty] decimal(18,4) NOT NULL CONSTRAINT [DF_sal_SalesInvoiceLine__ReturnedBaseQty] DEFAULT (0),
    [Description] nvarchar(300) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sal_SalesInvoiceLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_sal_SalesInvoiceLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sal_SalesInvoiceLine__Rule1] CHECK (Qty > 0 AND BaseQty > 0 AND ConversionFactor > 0),
    CONSTRAINT [CK_sal_SalesInvoiceLine__Rule2] CHECK (UnitPrice >= 0 AND LineTotal >= 0),
    CONSTRAINT [CK_sal_SalesInvoiceLine__Rule3] CHECK (DiscountPercent BETWEEN 0 AND 100)
);
GO

-- sal.SalesReturn: Sales returns, exchanges, damaged and warranty returns.
CREATE TABLE [sal].[SalesReturn] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ReturnNo] nvarchar(30) NOT NULL,
    [BranchId] bigint NOT NULL,
    [WarehouseId] bigint NOT NULL,
    [CustomerId] bigint NULL,
    [SalesInvoiceId] bigint NOT NULL,
    [ReturnDate] date NOT NULL,
    [ReturnType] varchar(30) NOT NULL CONSTRAINT [DF_sal_SalesReturn__ReturnType] DEFAULT ('Return'),
    [Reason] nvarchar(300) NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_sal_SalesReturn__Status] DEFAULT ('Draft'),
    [SubTotal] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesReturn__SubTotal] DEFAULT (0),
    [DiscountAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesReturn__DiscountAmount] DEFAULT (0),
    [TaxAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesReturn__TaxAmount] DEFAULT (0),
    [OtherCharges] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesReturn__OtherCharges] DEFAULT (0),
    [GrandTotal] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesReturn__GrandTotal] DEFAULT (0),
    [RefundedAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesReturn__RefundedAmount] DEFAULT (0),
    [CreditAdjustedAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesReturn__CreditAdjustedAmount] DEFAULT (0),
    [RefundPaymentMethodId] bigint NULL,
    [RefundCashBankAccountId] bigint NULL,
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_sal_SalesReturn__PostingStatus] DEFAULT ('NotPosted'),
    [JournalEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sal_SalesReturn__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_sal_SalesReturn__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_sal_SalesReturn] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sal_SalesReturn__ReturnType] CHECK ([ReturnType] IN ('Return','Exchange','Damaged','Warranty')),
    CONSTRAINT [CK_sal_SalesReturn__Status] CHECK ([Status] IN ('Draft','Posted','Cancelled','Reversed')),
    CONSTRAINT [CK_sal_SalesReturn__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_sal_SalesReturn__Rule1] CHECK (SubTotal >= 0 AND DiscountAmount >= 0 AND TaxAmount >= 0 AND GrandTotal >= 0)
);
GO

-- sal.SalesReturnLine: Return lines referencing original invoice lines.
CREATE TABLE [sal].[SalesReturnLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [SalesReturnId] bigint NOT NULL,
    [LineNo] int NOT NULL,
    [VariantId] bigint NOT NULL,
    [UnitId] bigint NOT NULL,
    [Qty] decimal(18,4) NOT NULL,
    [ConversionFactor] decimal(18,8) NOT NULL CONSTRAINT [DF_sal_SalesReturnLine__ConversionFactor] DEFAULT (1),
    [BaseQty] decimal(18,4) NOT NULL,
    [UnitPrice] decimal(18,4) NOT NULL,
    [DiscountPercent] decimal(9,4) NOT NULL CONSTRAINT [DF_sal_SalesReturnLine__DiscountPercent] DEFAULT (0),
    [DiscountAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesReturnLine__DiscountAmount] DEFAULT (0),
    [TaxRateId] bigint NULL,
    [TaxAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_SalesReturnLine__TaxAmount] DEFAULT (0),
    [LineTotal] decimal(18,2) NOT NULL,
    [SalesInvoiceLineId] bigint NOT NULL,
    [BatchId] bigint NULL,
    [UnitCost] decimal(18,4) NOT NULL CONSTRAINT [DF_sal_SalesReturnLine__UnitCost] DEFAULT (0),
    [ItemCondition] varchar(30) NOT NULL CONSTRAINT [DF_sal_SalesReturnLine__ItemCondition] DEFAULT ('Good'),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sal_SalesReturnLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_sal_SalesReturnLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sal_SalesReturnLine__ItemCondition] CHECK ([ItemCondition] IN ('Good','Damaged','Scrap')),
    CONSTRAINT [CK_sal_SalesReturnLine__Rule1] CHECK (Qty > 0 AND BaseQty > 0 AND ConversionFactor > 0),
    CONSTRAINT [CK_sal_SalesReturnLine__Rule2] CHECK (UnitPrice >= 0 AND LineTotal >= 0),
    CONSTRAINT [CK_sal_SalesReturnLine__Rule3] CHECK (DiscountPercent BETWEEN 0 AND 100)
);
GO

-- sal.Vehicle: Delivery vehicles.
CREATE TABLE [sal].[Vehicle] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(20) NOT NULL,
    [RegistrationNo] nvarchar(30) NOT NULL,
    [VehicleType] nvarchar(50) NULL,
    [CapacityKg] decimal(18,4) NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_sal_Vehicle__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sal_Vehicle__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_sal_Vehicle__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_sal_Vehicle] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- sal.DeliveryOrder: Delivery (and optional installation) of goods to customers.
CREATE TABLE [sal].[DeliveryOrder] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [DeliveryNo] nvarchar(30) NOT NULL,
    [BranchId] bigint NOT NULL,
    [WarehouseId] bigint NOT NULL,
    [SalesOrderId] bigint NULL,
    [SalesInvoiceId] bigint NULL,
    [CustomerId] bigint NOT NULL,
    [DeliveryAddressId] bigint NULL,
    [AddressText] nvarchar(400) NULL,
    [ContactPhone] nvarchar(30) NULL,
    [ScheduledDate] date NULL,
    [VehicleId] bigint NULL,
    [DriverEmployeeId] bigint NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_sal_DeliveryOrder__Status] DEFAULT ('Pending'),
    [DispatchedAt] datetime2(3) NULL,
    [DeliveredAt] datetime2(3) NULL,
    [ReceivedByName] nvarchar(150) NULL,
    [ReceiverPhone] nvarchar(30) NULL,
    [SignaturePath] nvarchar(300) NULL,
    [DeliveryCharge] decimal(18,2) NOT NULL CONSTRAINT [DF_sal_DeliveryOrder__DeliveryCharge] DEFAULT (0),
    [InstallationRequired] bit NOT NULL CONSTRAINT [DF_sal_DeliveryOrder__InstallationRequired] DEFAULT (0),
    [InstallationDone] bit NOT NULL CONSTRAINT [DF_sal_DeliveryOrder__InstallationDone] DEFAULT (0),
    [StockPostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_sal_DeliveryOrder__StockPostingStatus] DEFAULT ('NotRequired'),
    [Notes] nvarchar(500) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sal_DeliveryOrder__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_sal_DeliveryOrder__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_sal_DeliveryOrder] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sal_DeliveryOrder__Status] CHECK ([Status] IN ('Pending','Scheduled','OutForDelivery','Delivered','Failed','Cancelled')),
    CONSTRAINT [CK_sal_DeliveryOrder__StockPostingStatus] CHECK ([StockPostingStatus] IN ('NotRequired','NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_sal_DeliveryOrder__Rule1] CHECK (SalesOrderId IS NOT NULL OR SalesInvoiceId IS NOT NULL)
);
GO

-- sal.DeliveryOrderLine: Delivered quantities.
CREATE TABLE [sal].[DeliveryOrderLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [DeliveryOrderId] bigint NOT NULL,
    [LineNo] int NOT NULL,
    [SalesOrderLineId] bigint NULL,
    [SalesInvoiceLineId] bigint NULL,
    [VariantId] bigint NOT NULL,
    [UnitId] bigint NOT NULL,
    [BaseQty] decimal(18,4) NOT NULL,
    [BatchId] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sal_DeliveryOrderLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_sal_DeliveryOrderLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sal_DeliveryOrderLine__Rule1] CHECK (BaseQty > 0)
);
GO

-- sal.CommissionRule: Salesperson / dealer / distributor commission rules.
CREATE TABLE [sal].[CommissionRule] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [RuleScope] varchar(30) NOT NULL CONSTRAINT [DF_sal_CommissionRule__RuleScope] DEFAULT ('SalesPerson'),
    [BasedOn] varchar(30) NOT NULL CONSTRAINT [DF_sal_CommissionRule__BasedOn] DEFAULT ('InvoiceTotal'),
    [CategoryId] bigint NULL,
    [EmployeeId] bigint NULL,
    [CustomerId] bigint NULL,
    [RatePercent] decimal(9,4) NOT NULL,
    [MinAmount] decimal(18,2) NULL,
    [ValidFrom] date NULL,
    [ValidTo] date NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_sal_CommissionRule__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sal_CommissionRule__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_sal_CommissionRule__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_sal_CommissionRule] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sal_CommissionRule__RuleScope] CHECK ([RuleScope] IN ('SalesPerson','Dealer','Distributor')),
    CONSTRAINT [CK_sal_CommissionRule__BasedOn] CHECK ([BasedOn] IN ('InvoiceTotal','Profit','Collection')),
    CONSTRAINT [CK_sal_CommissionRule__Rule1] CHECK (RatePercent BETWEEN 0 AND 100)
);
GO

-- sal.CommissionEntry: Accrued and paid commission per invoice.
CREATE TABLE [sal].[CommissionEntry] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [SalesInvoiceId] bigint NOT NULL,
    [RuleId] bigint NULL,
    [EmployeeId] bigint NULL,
    [CustomerId] bigint NULL,
    [BaseAmount] decimal(18,2) NOT NULL,
    [RatePercent] decimal(9,4) NOT NULL,
    [CommissionAmount] decimal(18,2) NOT NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_sal_CommissionEntry__Status] DEFAULT ('Accrued'),
    [PaidAt] datetime2(3) NULL,
    [PayrollLineId] bigint NULL,
    [JournalEntryId] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sal_CommissionEntry__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_sal_CommissionEntry__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_sal_CommissionEntry] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sal_CommissionEntry__Status] CHECK ([Status] IN ('Accrued','Approved','Paid','Reversed')),
    CONSTRAINT [CK_sal_CommissionEntry__Rule1] CHECK (EmployeeId IS NOT NULL OR CustomerId IS NOT NULL)
);
GO

-- pay.CustomerReceipt: Money received from customers (invoice, advance, installment, down payment).
CREATE TABLE [pay].[CustomerReceipt] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ReceiptNo] nvarchar(30) NOT NULL,
    [BranchId] bigint NOT NULL,
    [CustomerId] bigint NULL,
    [ReceiptDate] date NOT NULL,
    [ReceiptType] varchar(30) NOT NULL CONSTRAINT [DF_pay_CustomerReceipt__ReceiptType] DEFAULT ('InvoicePayment'),
    [PaymentMethodId] bigint NOT NULL,
    [CashBankAccountId] bigint NOT NULL,
    [Amount] decimal(18,2) NOT NULL,
    [AllocatedAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pay_CustomerReceipt__AllocatedAmount] DEFAULT (0),
    [ReferenceNo] nvarchar(100) NULL,
    [ChequeNo] nvarchar(30) NULL,
    [ChequeDate] date NULL,
    [PosSessionId] bigint NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_pay_CustomerReceipt__Status] DEFAULT ('Draft'),
    [IdempotencyKey] nvarchar(100) NULL,
    [Notes] nvarchar(300) NULL,
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_pay_CustomerReceipt__PostingStatus] DEFAULT ('NotPosted'),
    [JournalEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_pay_CustomerReceipt__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_pay_CustomerReceipt__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_pay_CustomerReceipt] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_pay_CustomerReceipt__ReceiptType] CHECK ([ReceiptType] IN ('InvoicePayment','Advance','InstallmentCollection','DownPayment','Other')),
    CONSTRAINT [CK_pay_CustomerReceipt__Status] CHECK ([Status] IN ('Draft','Posted','Reversed')),
    CONSTRAINT [CK_pay_CustomerReceipt__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_pay_CustomerReceipt__Rule1] CHECK (Amount > 0 AND AllocatedAmount BETWEEN 0 AND Amount)
);
GO

-- pay.CustomerReceiptAllocation: Allocation of a receipt to invoices or sales orders (advance).
CREATE TABLE [pay].[CustomerReceiptAllocation] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ReceiptId] bigint NOT NULL,
    [SalesInvoiceId] bigint NULL,
    [SalesOrderId] bigint NULL,
    [Amount] decimal(18,2) NOT NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_pay_CustomerReceiptAllocation__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_pay_CustomerReceiptAllocation] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_pay_CustomerReceiptAllocation__Rule1] CHECK (Amount > 0),
    CONSTRAINT [CK_pay_CustomerReceiptAllocation__Rule2] CHECK (SalesInvoiceId IS NOT NULL OR SalesOrderId IS NOT NULL)
);
GO

-- pay.SupplierPayment: Payments to suppliers.
CREATE TABLE [pay].[SupplierPayment] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [PaymentNo] nvarchar(30) NOT NULL,
    [BranchId] bigint NOT NULL,
    [SupplierId] bigint NOT NULL,
    [PaymentDate] date NOT NULL,
    [PaymentMethodId] bigint NOT NULL,
    [CashBankAccountId] bigint NOT NULL,
    [Amount] decimal(18,2) NOT NULL,
    [AllocatedAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pay_SupplierPayment__AllocatedAmount] DEFAULT (0),
    [ReferenceNo] nvarchar(100) NULL,
    [ChequeNo] nvarchar(30) NULL,
    [ChequeDate] date NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_pay_SupplierPayment__Status] DEFAULT ('Draft'),
    [IdempotencyKey] nvarchar(100) NULL,
    [Notes] nvarchar(300) NULL,
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_pay_SupplierPayment__PostingStatus] DEFAULT ('NotPosted'),
    [JournalEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_pay_SupplierPayment__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_pay_SupplierPayment__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_pay_SupplierPayment] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_pay_SupplierPayment__Status] CHECK ([Status] IN ('Draft','Posted','Reversed')),
    CONSTRAINT [CK_pay_SupplierPayment__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_pay_SupplierPayment__Rule1] CHECK (Amount > 0 AND AllocatedAmount BETWEEN 0 AND Amount)
);
GO

-- pur.PurchaseOrder: Purchase orders.
CREATE TABLE [pur].[PurchaseOrder] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [PoNo] nvarchar(30) NOT NULL,
    [BranchId] bigint NOT NULL,
    [SupplierId] bigint NOT NULL,
    [WarehouseId] bigint NOT NULL,
    [OrderDate] date NOT NULL,
    [ExpectedDate] date NULL,
    [CurrencyId] bigint NOT NULL,
    [ExchangeRate] decimal(18,8) NOT NULL CONSTRAINT [DF_pur_PurchaseOrder__ExchangeRate] DEFAULT (1),
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_pur_PurchaseOrder__Status] DEFAULT ('Draft'),
    [ApprovedBy] bigint NULL,
    [ApprovedAt] datetime2(3) NULL,
    [Notes] nvarchar(1000) NULL,
    [SubTotal] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseOrder__SubTotal] DEFAULT (0),
    [DiscountAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseOrder__DiscountAmount] DEFAULT (0),
    [TaxAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseOrder__TaxAmount] DEFAULT (0),
    [OtherCharges] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseOrder__OtherCharges] DEFAULT (0),
    [GrandTotal] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseOrder__GrandTotal] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_pur_PurchaseOrder__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_pur_PurchaseOrder__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_pur_PurchaseOrder] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_pur_PurchaseOrder__Status] CHECK ([Status] IN ('Draft','Approved','PartiallyReceived','Received','Closed','Cancelled')),
    CONSTRAINT [CK_pur_PurchaseOrder__Rule1] CHECK (SubTotal >= 0 AND DiscountAmount >= 0 AND TaxAmount >= 0 AND GrandTotal >= 0)
);
GO

-- pur.PurchaseOrderLine: PO lines with received progress.
CREATE TABLE [pur].[PurchaseOrderLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [PurchaseOrderId] bigint NOT NULL,
    [LineNo] int NOT NULL,
    [VariantId] bigint NOT NULL,
    [UnitId] bigint NOT NULL,
    [Qty] decimal(18,4) NOT NULL,
    [ConversionFactor] decimal(18,8) NOT NULL CONSTRAINT [DF_pur_PurchaseOrderLine__ConversionFactor] DEFAULT (1),
    [BaseQty] decimal(18,4) NOT NULL,
    [UnitPrice] decimal(18,4) NOT NULL,
    [DiscountPercent] decimal(9,4) NOT NULL CONSTRAINT [DF_pur_PurchaseOrderLine__DiscountPercent] DEFAULT (0),
    [DiscountAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseOrderLine__DiscountAmount] DEFAULT (0),
    [TaxRateId] bigint NULL,
    [TaxAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseOrderLine__TaxAmount] DEFAULT (0),
    [LineTotal] decimal(18,2) NOT NULL,
    [ReceivedBaseQty] decimal(18,4) NOT NULL CONSTRAINT [DF_pur_PurchaseOrderLine__ReceivedBaseQty] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_pur_PurchaseOrderLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_pur_PurchaseOrderLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_pur_PurchaseOrderLine__Rule1] CHECK (Qty > 0 AND BaseQty > 0 AND ConversionFactor > 0),
    CONSTRAINT [CK_pur_PurchaseOrderLine__Rule2] CHECK (UnitPrice >= 0 AND LineTotal >= 0),
    CONSTRAINT [CK_pur_PurchaseOrderLine__Rule3] CHECK (DiscountPercent BETWEEN 0 AND 100)
);
GO

-- pur.GoodsReceipt: Goods received note (stock-in).
CREATE TABLE [pur].[GoodsReceipt] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [GrnNo] nvarchar(30) NOT NULL,
    [BranchId] bigint NOT NULL,
    [SupplierId] bigint NOT NULL,
    [WarehouseId] bigint NOT NULL,
    [PurchaseOrderId] bigint NULL,
    [ReceiptDate] date NOT NULL,
    [SupplierChallanNo] nvarchar(60) NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_pur_GoodsReceipt__Status] DEFAULT ('Draft'),
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_pur_GoodsReceipt__PostingStatus] DEFAULT ('NotPosted'),
    [Notes] nvarchar(500) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_pur_GoodsReceipt__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_pur_GoodsReceipt__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_pur_GoodsReceipt] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_pur_GoodsReceipt__Status] CHECK ([Status] IN ('Draft','Posted','Cancelled','Reversed')),
    CONSTRAINT [CK_pur_GoodsReceipt__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed'))
);
GO

-- pur.GoodsReceiptLine: GRN lines with batch and expiry.
CREATE TABLE [pur].[GoodsReceiptLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [GoodsReceiptId] bigint NOT NULL,
    [LineNo] int NOT NULL,
    [VariantId] bigint NOT NULL,
    [UnitId] bigint NOT NULL,
    [Qty] decimal(18,4) NOT NULL,
    [ConversionFactor] decimal(18,8) NOT NULL CONSTRAINT [DF_pur_GoodsReceiptLine__ConversionFactor] DEFAULT (1),
    [BaseQty] decimal(18,4) NOT NULL,
    [UnitPrice] decimal(18,4) NOT NULL,
    [DiscountPercent] decimal(9,4) NOT NULL CONSTRAINT [DF_pur_GoodsReceiptLine__DiscountPercent] DEFAULT (0),
    [DiscountAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_GoodsReceiptLine__DiscountAmount] DEFAULT (0),
    [TaxRateId] bigint NULL,
    [TaxAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_GoodsReceiptLine__TaxAmount] DEFAULT (0),
    [LineTotal] decimal(18,2) NOT NULL,
    [PurchaseOrderLineId] bigint NULL,
    [BatchId] bigint NULL,
    [BatchNo] nvarchar(60) NULL,
    [ExpiryDate] date NULL,
    [QcStatus] varchar(30) NOT NULL CONSTRAINT [DF_pur_GoodsReceiptLine__QcStatus] DEFAULT ('NotRequired'),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_pur_GoodsReceiptLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_pur_GoodsReceiptLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_pur_GoodsReceiptLine__QcStatus] CHECK ([QcStatus] IN ('NotRequired','Pending','Passed','Failed','Accepted')),
    CONSTRAINT [CK_pur_GoodsReceiptLine__Rule1] CHECK (Qty > 0 AND BaseQty > 0 AND ConversionFactor > 0),
    CONSTRAINT [CK_pur_GoodsReceiptLine__Rule2] CHECK (UnitPrice >= 0 AND LineTotal >= 0),
    CONSTRAINT [CK_pur_GoodsReceiptLine__Rule3] CHECK (DiscountPercent BETWEEN 0 AND 100)
);
GO

-- pur.PurchaseInvoice: Supplier bill. Posts stock itself when no GRN is used.
CREATE TABLE [pur].[PurchaseInvoice] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [InvoiceNo] nvarchar(30) NOT NULL,
    [SupplierInvoiceNo] nvarchar(60) NOT NULL,
    [BranchId] bigint NOT NULL,
    [SupplierId] bigint NOT NULL,
    [WarehouseId] bigint NULL,
    [PurchaseOrderId] bigint NULL,
    [GoodsReceiptId] bigint NULL,
    [InvoiceDate] date NOT NULL,
    [DueDate] date NULL,
    [CurrencyId] bigint NOT NULL,
    [ExchangeRate] decimal(18,8) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoice__ExchangeRate] DEFAULT (1),
    [AffectsStock] bit NOT NULL CONSTRAINT [DF_pur_PurchaseInvoice__AffectsStock] DEFAULT (1),
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoice__Status] DEFAULT ('Draft'),
    [SubTotal] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoice__SubTotal] DEFAULT (0),
    [DiscountAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoice__DiscountAmount] DEFAULT (0),
    [TaxAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoice__TaxAmount] DEFAULT (0),
    [OtherCharges] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoice__OtherCharges] DEFAULT (0),
    [GrandTotal] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoice__GrandTotal] DEFAULT (0),
    [PaidAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoice__PaidAmount] DEFAULT (0),
    [CreditAdjustedAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoice__CreditAdjustedAmount] DEFAULT (0),
    [DueAmount] AS (GrandTotal-PaidAmount-CreditAdjustedAmount) PERSISTED,
    [Notes] nvarchar(1000) NULL,
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoice__PostingStatus] DEFAULT ('NotPosted'),
    [JournalEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoice__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_pur_PurchaseInvoice__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_pur_PurchaseInvoice] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_pur_PurchaseInvoice__Status] CHECK ([Status] IN ('Draft','Approved','Posted','Cancelled','Reversed')),
    CONSTRAINT [CK_pur_PurchaseInvoice__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_pur_PurchaseInvoice__Rule1] CHECK (SubTotal >= 0 AND DiscountAmount >= 0 AND TaxAmount >= 0 AND GrandTotal >= 0)
);
GO

-- pur.PurchaseInvoiceLine: Bill lines.
CREATE TABLE [pur].[PurchaseInvoiceLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [PurchaseInvoiceId] bigint NOT NULL,
    [LineNo] int NOT NULL,
    [VariantId] bigint NOT NULL,
    [UnitId] bigint NOT NULL,
    [Qty] decimal(18,4) NOT NULL,
    [ConversionFactor] decimal(18,8) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoiceLine__ConversionFactor] DEFAULT (1),
    [BaseQty] decimal(18,4) NOT NULL,
    [UnitPrice] decimal(18,4) NOT NULL,
    [DiscountPercent] decimal(9,4) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoiceLine__DiscountPercent] DEFAULT (0),
    [DiscountAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoiceLine__DiscountAmount] DEFAULT (0),
    [TaxRateId] bigint NULL,
    [TaxAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoiceLine__TaxAmount] DEFAULT (0),
    [LineTotal] decimal(18,2) NOT NULL,
    [GoodsReceiptLineId] bigint NULL,
    [PurchaseOrderLineId] bigint NULL,
    [BatchId] bigint NULL,
    [BatchNo] nvarchar(60) NULL,
    [ExpiryDate] date NULL,
    [ReturnedBaseQty] decimal(18,4) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoiceLine__ReturnedBaseQty] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_pur_PurchaseInvoiceLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_pur_PurchaseInvoiceLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_pur_PurchaseInvoiceLine__Rule1] CHECK (Qty > 0 AND BaseQty > 0 AND ConversionFactor > 0),
    CONSTRAINT [CK_pur_PurchaseInvoiceLine__Rule2] CHECK (UnitPrice >= 0 AND LineTotal >= 0),
    CONSTRAINT [CK_pur_PurchaseInvoiceLine__Rule3] CHECK (DiscountPercent BETWEEN 0 AND 100)
);
GO

-- pur.PurchaseReturn: Returns to suppliers.
CREATE TABLE [pur].[PurchaseReturn] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ReturnNo] nvarchar(30) NOT NULL,
    [BranchId] bigint NOT NULL,
    [SupplierId] bigint NOT NULL,
    [WarehouseId] bigint NOT NULL,
    [PurchaseInvoiceId] bigint NULL,
    [ReturnDate] date NOT NULL,
    [Reason] nvarchar(300) NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_pur_PurchaseReturn__Status] DEFAULT ('Draft'),
    [SubTotal] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseReturn__SubTotal] DEFAULT (0),
    [DiscountAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseReturn__DiscountAmount] DEFAULT (0),
    [TaxAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseReturn__TaxAmount] DEFAULT (0),
    [OtherCharges] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseReturn__OtherCharges] DEFAULT (0),
    [GrandTotal] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseReturn__GrandTotal] DEFAULT (0),
    [RefundedAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseReturn__RefundedAmount] DEFAULT (0),
    [CreditAdjustedAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseReturn__CreditAdjustedAmount] DEFAULT (0),
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_pur_PurchaseReturn__PostingStatus] DEFAULT ('NotPosted'),
    [JournalEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_pur_PurchaseReturn__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_pur_PurchaseReturn__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_pur_PurchaseReturn] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_pur_PurchaseReturn__Status] CHECK ([Status] IN ('Draft','Posted','Cancelled','Reversed')),
    CONSTRAINT [CK_pur_PurchaseReturn__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_pur_PurchaseReturn__Rule1] CHECK (SubTotal >= 0 AND DiscountAmount >= 0 AND TaxAmount >= 0 AND GrandTotal >= 0)
);
GO

-- pur.PurchaseReturnLine: Return lines at original cost.
CREATE TABLE [pur].[PurchaseReturnLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [PurchaseReturnId] bigint NOT NULL,
    [LineNo] int NOT NULL,
    [VariantId] bigint NOT NULL,
    [UnitId] bigint NOT NULL,
    [Qty] decimal(18,4) NOT NULL,
    [ConversionFactor] decimal(18,8) NOT NULL CONSTRAINT [DF_pur_PurchaseReturnLine__ConversionFactor] DEFAULT (1),
    [BaseQty] decimal(18,4) NOT NULL,
    [UnitPrice] decimal(18,4) NOT NULL,
    [DiscountPercent] decimal(9,4) NOT NULL CONSTRAINT [DF_pur_PurchaseReturnLine__DiscountPercent] DEFAULT (0),
    [DiscountAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseReturnLine__DiscountAmount] DEFAULT (0),
    [TaxRateId] bigint NULL,
    [TaxAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_pur_PurchaseReturnLine__TaxAmount] DEFAULT (0),
    [LineTotal] decimal(18,2) NOT NULL,
    [PurchaseInvoiceLineId] bigint NULL,
    [BatchId] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_pur_PurchaseReturnLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_pur_PurchaseReturnLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_pur_PurchaseReturnLine__Rule1] CHECK (Qty > 0 AND BaseQty > 0 AND ConversionFactor > 0),
    CONSTRAINT [CK_pur_PurchaseReturnLine__Rule2] CHECK (UnitPrice >= 0 AND LineTotal >= 0),
    CONSTRAINT [CK_pur_PurchaseReturnLine__Rule3] CHECK (DiscountPercent BETWEEN 0 AND 100)
);
GO

-- pay.SupplierPaymentAllocation: Allocation of supplier payments to bills.
CREATE TABLE [pay].[SupplierPaymentAllocation] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [PaymentId] bigint NOT NULL,
    [PurchaseInvoiceId] bigint NOT NULL,
    [Amount] decimal(18,2) NOT NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_pay_SupplierPaymentAllocation__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_pay_SupplierPaymentAllocation] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_pay_SupplierPaymentAllocation__Rule1] CHECK (Amount > 0)
);
GO

-- exp.ExpenseCategory: Expense heads mapped to ledger accounts.
CREATE TABLE [exp].[ExpenseCategory] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [NameBn] nvarchar(150) NULL,
    [ExpenseAccountId] bigint NOT NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_exp_ExpenseCategory__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_exp_ExpenseCategory__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_exp_ExpenseCategory__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_exp_ExpenseCategory] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- exp.Expense: Operating expenses with approval and posting.
CREATE TABLE [exp].[Expense] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ExpenseNo] nvarchar(30) NOT NULL,
    [BranchId] bigint NULL,
    [FactoryId] bigint NULL,
    [ExpenseCategoryId] bigint NOT NULL,
    [ExpenseDate] date NOT NULL,
    [Amount] decimal(18,2) NOT NULL,
    [TaxAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_exp_Expense__TaxAmount] DEFAULT (0),
    [PayeeName] nvarchar(150) NULL,
    [SupplierId] bigint NULL,
    [PaymentMethodId] bigint NULL,
    [CashBankAccountId] bigint NULL,
    [CostCenterId] bigint NULL,
    [ProjectId] bigint NULL,
    [ReferenceNo] nvarchar(100) NULL,
    [Description] nvarchar(500) NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_exp_Expense__Status] DEFAULT ('Draft'),
    [ApprovedBy] bigint NULL,
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_exp_Expense__PostingStatus] DEFAULT ('NotPosted'),
    [JournalEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_exp_Expense__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_exp_Expense__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_exp_Expense] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_exp_Expense__Status] CHECK ([Status] IN ('Draft','Approved','Posted','Cancelled','Reversed')),
    CONSTRAINT [CK_exp_Expense__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_exp_Expense__Rule1] CHECK (Amount > 0)
);
GO

-- exp.IncomeCategory: Other-income heads mapped to ledger accounts.
CREATE TABLE [exp].[IncomeCategory] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [NameBn] nvarchar(150) NULL,
    [IncomeAccountId] bigint NOT NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_exp_IncomeCategory__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_exp_IncomeCategory__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_exp_IncomeCategory__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_exp_IncomeCategory] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- exp.IncomeEntry: Non-sales income (rent, scrap sale, commission received ...).
CREATE TABLE [exp].[IncomeEntry] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [IncomeNo] nvarchar(30) NOT NULL,
    [BranchId] bigint NULL,
    [IncomeCategoryId] bigint NOT NULL,
    [IncomeDate] date NOT NULL,
    [Amount] decimal(18,2) NOT NULL,
    [ReceivedFrom] nvarchar(150) NULL,
    [PaymentMethodId] bigint NULL,
    [CashBankAccountId] bigint NULL,
    [ProjectId] bigint NULL,
    [Description] nvarchar(500) NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_exp_IncomeEntry__Status] DEFAULT ('Draft'),
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_exp_IncomeEntry__PostingStatus] DEFAULT ('NotPosted'),
    [JournalEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_exp_IncomeEntry__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_exp_IncomeEntry__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_exp_IncomeEntry] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_exp_IncomeEntry__Status] CHECK ([Status] IN ('Draft','Posted','Cancelled','Reversed')),
    CONSTRAINT [CK_exp_IncomeEntry__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_exp_IncomeEntry__Rule1] CHECK (Amount > 0)
);
GO

-- mfg.WorkCenter: Work centres inside a factory.
CREATE TABLE [mfg].[WorkCenter] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [FactoryId] bigint NOT NULL,
    [Code] nvarchar(20) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [NameBn] nvarchar(150) NULL,
    [CapacityMinutesPerDay] int NULL,
    [HourlyCost] decimal(18,2) NOT NULL CONSTRAINT [DF_mfg_WorkCenter__HourlyCost] DEFAULT (0),
    [OverheadRatePerHour] decimal(18,2) NOT NULL CONSTRAINT [DF_mfg_WorkCenter__OverheadRatePerHour] DEFAULT (0),
    [IsActive] bit NOT NULL CONSTRAINT [DF_mfg_WorkCenter__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_mfg_WorkCenter__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_mfg_WorkCenter__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_mfg_WorkCenter] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- mfg.Operation: Manufacturing operations (cutting, edging, assembly, finishing, upholstery ...).
CREATE TABLE [mfg].[Operation] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(20) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [NameBn] nvarchar(150) NULL,
    [DefaultWorkCenterId] bigint NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_mfg_Operation__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_mfg_Operation__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_mfg_Operation__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_mfg_Operation] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- mfg.Bom: Bill of materials header (versioned).
CREATE TABLE [mfg].[Bom] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(40) NOT NULL,
    [VariantId] bigint NOT NULL,
    [VersionNo] int NOT NULL CONSTRAINT [DF_mfg_Bom__VersionNo] DEFAULT (1),
    [Name] nvarchar(200) NULL,
    [OutputQty] decimal(18,4) NOT NULL CONSTRAINT [DF_mfg_Bom__OutputQty] DEFAULT (1),
    [UnitId] bigint NOT NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_mfg_Bom__Status] DEFAULT ('Draft'),
    [IsDefault] bit NOT NULL CONSTRAINT [DF_mfg_Bom__IsDefault] DEFAULT (0),
    [EffectiveFrom] date NULL,
    [EffectiveTo] date NULL,
    [YieldPercent] decimal(9,4) NOT NULL CONSTRAINT [DF_mfg_Bom__YieldPercent] DEFAULT (100),
    [StdLabourCost] decimal(18,2) NOT NULL CONSTRAINT [DF_mfg_Bom__StdLabourCost] DEFAULT (0),
    [StdOverheadCost] decimal(18,2) NOT NULL CONSTRAINT [DF_mfg_Bom__StdOverheadCost] DEFAULT (0),
    [Notes] nvarchar(1000) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_mfg_Bom__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_mfg_Bom__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_mfg_Bom] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_mfg_Bom__Status] CHECK ([Status] IN ('Draft','Active','Obsolete')),
    CONSTRAINT [CK_mfg_Bom__Rule1] CHECK (OutputQty > 0),
    CONSTRAINT [CK_mfg_Bom__Rule2] CHECK (YieldPercent > 0 AND YieldPercent <= 100)
);
GO

-- mfg.BomLine: BOM components (raw materials, semi-finished, sub-BOMs).
CREATE TABLE [mfg].[BomLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [BomId] bigint NOT NULL,
    [LineNo] int NOT NULL,
    [ComponentVariantId] bigint NOT NULL,
    [Qty] decimal(18,4) NOT NULL,
    [UnitId] bigint NOT NULL,
    [BaseQty] decimal(18,4) NOT NULL,
    [ScrapPercent] decimal(9,4) NOT NULL CONSTRAINT [DF_mfg_BomLine__ScrapPercent] DEFAULT (0),
    [IsOptional] bit NOT NULL CONSTRAINT [DF_mfg_BomLine__IsOptional] DEFAULT (0),
    [SubBomId] bigint NULL,
    [Notes] nvarchar(300) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_mfg_BomLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_mfg_BomLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_mfg_BomLine__Rule1] CHECK (Qty > 0 AND BaseQty > 0),
    CONSTRAINT [CK_mfg_BomLine__Rule2] CHECK (ScrapPercent BETWEEN 0 AND 100)
);
GO

-- mfg.BomOperation: Routing: operations, standard minutes and labour rate per BOM.
CREATE TABLE [mfg].[BomOperation] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [BomId] bigint NOT NULL,
    [Sequence] int NOT NULL,
    [OperationId] bigint NOT NULL,
    [WorkCenterId] bigint NOT NULL,
    [StdMinutes] decimal(18,4) NOT NULL,
    [LabourRatePerHour] decimal(18,2) NOT NULL CONSTRAINT [DF_mfg_BomOperation__LabourRatePerHour] DEFAULT (0),
    [OverheadRatePerHour] decimal(18,2) NOT NULL CONSTRAINT [DF_mfg_BomOperation__OverheadRatePerHour] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_mfg_BomOperation__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_mfg_BomOperation] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- mfg.ProductionPlan: Production plan for a period.
CREATE TABLE [mfg].[ProductionPlan] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [PlanNo] nvarchar(30) NOT NULL,
    [FactoryId] bigint NOT NULL,
    [PeriodStart] date NOT NULL,
    [PeriodEnd] date NOT NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_mfg_ProductionPlan__Status] DEFAULT ('Draft'),
    [Notes] nvarchar(500) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_mfg_ProductionPlan__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_mfg_ProductionPlan__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_mfg_ProductionPlan] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_mfg_ProductionPlan__Status] CHECK ([Status] IN ('Draft','Approved','InExecution','Closed','Cancelled')),
    CONSTRAINT [CK_mfg_ProductionPlan__Rule1] CHECK (PeriodEnd >= PeriodStart)
);
GO

-- mfg.ProductionPlanLine: Planned items, linked to demand.
CREATE TABLE [mfg].[ProductionPlanLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [PlanId] bigint NOT NULL,
    [LineNo] int NOT NULL,
    [VariantId] bigint NOT NULL,
    [BomId] bigint NULL,
    [PlannedQty] decimal(18,4) NOT NULL,
    [UnitId] bigint NOT NULL,
    [SalesOrderId] bigint NULL,
    [CustomOrderItemId] bigint NULL,
    [Priority] tinyint NOT NULL CONSTRAINT [DF_mfg_ProductionPlanLine__Priority] DEFAULT (5),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_mfg_ProductionPlanLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_mfg_ProductionPlanLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_mfg_ProductionPlanLine__Rule1] CHECK (PlannedQty > 0)
);
GO

-- mfg.ProductionOrder: Work order. Cost columns are roll-ups of mfg.ProductionCostLine.
CREATE TABLE [mfg].[ProductionOrder] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [OrderNo] nvarchar(30) NOT NULL,
    [FactoryId] bigint NOT NULL,
    [VariantId] bigint NOT NULL,
    [BomId] bigint NOT NULL,
    [PlanId] bigint NULL,
    [SalesOrderId] bigint NULL,
    [CustomOrderItemId] bigint NULL,
    [ProjectId] bigint NULL,
    [PlannedQty] decimal(18,4) NOT NULL,
    [ProducedQty] decimal(18,4) NOT NULL CONSTRAINT [DF_mfg_ProductionOrder__ProducedQty] DEFAULT (0),
    [RejectedQty] decimal(18,4) NOT NULL CONSTRAINT [DF_mfg_ProductionOrder__RejectedQty] DEFAULT (0),
    [UnitId] bigint NOT NULL,
    [Priority] tinyint NOT NULL CONSTRAINT [DF_mfg_ProductionOrder__Priority] DEFAULT (5),
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_mfg_ProductionOrder__Status] DEFAULT ('Draft'),
    [PlannedStart] date NULL,
    [PlannedEnd] date NULL,
    [ActualStart] datetime2(3) NULL,
    [ActualEnd] datetime2(3) NULL,
    [MaterialWarehouseId] bigint NOT NULL,
    [OutputWarehouseId] bigint NOT NULL,
    [MaterialCost] decimal(18,2) NOT NULL CONSTRAINT [DF_mfg_ProductionOrder__MaterialCost] DEFAULT (0),
    [LabourCost] decimal(18,2) NOT NULL CONSTRAINT [DF_mfg_ProductionOrder__LabourCost] DEFAULT (0),
    [OverheadCost] decimal(18,2) NOT NULL CONSTRAINT [DF_mfg_ProductionOrder__OverheadCost] DEFAULT (0),
    [WastageCost] decimal(18,2) NOT NULL CONSTRAINT [DF_mfg_ProductionOrder__WastageCost] DEFAULT (0),
    [TotalCost] AS (MaterialCost+LabourCost+OverheadCost) PERSISTED,
    [Notes] nvarchar(500) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_mfg_ProductionOrder__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_mfg_ProductionOrder__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_mfg_ProductionOrder] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_mfg_ProductionOrder__Status] CHECK ([Status] IN ('Draft','Released','InProgress','Completed','Closed','Cancelled')),
    CONSTRAINT [CK_mfg_ProductionOrder__Rule1] CHECK (PlannedQty > 0 AND ProducedQty >= 0 AND RejectedQty >= 0)
);
GO

-- mfg.ProductionOrderMaterial: Material requirement per order with issued / consumed / wasted tracking.
CREATE TABLE [mfg].[ProductionOrderMaterial] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ProductionOrderId] bigint NOT NULL,
    [LineNo] int NOT NULL,
    [ComponentVariantId] bigint NOT NULL,
    [UnitId] bigint NOT NULL,
    [PlannedBaseQty] decimal(18,4) NOT NULL,
    [IssuedBaseQty] decimal(18,4) NOT NULL CONSTRAINT [DF_mfg_ProductionOrderMaterial__IssuedBaseQty] DEFAULT (0),
    [ConsumedBaseQty] decimal(18,4) NOT NULL CONSTRAINT [DF_mfg_ProductionOrderMaterial__ConsumedBaseQty] DEFAULT (0),
    [ReturnedBaseQty] decimal(18,4) NOT NULL CONSTRAINT [DF_mfg_ProductionOrderMaterial__ReturnedBaseQty] DEFAULT (0),
    [WastedBaseQty] decimal(18,4) NOT NULL CONSTRAINT [DF_mfg_ProductionOrderMaterial__WastedBaseQty] DEFAULT (0),
    [StdUnitCost] decimal(18,4) NOT NULL CONSTRAINT [DF_mfg_ProductionOrderMaterial__StdUnitCost] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_mfg_ProductionOrderMaterial__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_mfg_ProductionOrderMaterial] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- mfg.MaterialIssue: Issue of raw material to production (or return to store).
CREATE TABLE [mfg].[MaterialIssue] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [IssueNo] nvarchar(30) NOT NULL,
    [ProductionOrderId] bigint NOT NULL,
    [WarehouseId] bigint NOT NULL,
    [IssueDate] date NOT NULL,
    [IssueType] varchar(30) NOT NULL CONSTRAINT [DF_mfg_MaterialIssue__IssueType] DEFAULT ('Issue'),
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_mfg_MaterialIssue__Status] DEFAULT ('Draft'),
    [Notes] nvarchar(300) NULL,
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_mfg_MaterialIssue__PostingStatus] DEFAULT ('NotPosted'),
    [JournalEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_mfg_MaterialIssue__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_mfg_MaterialIssue__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_mfg_MaterialIssue] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_mfg_MaterialIssue__IssueType] CHECK ([IssueType] IN ('Issue','Return')),
    CONSTRAINT [CK_mfg_MaterialIssue__Status] CHECK ([Status] IN ('Draft','Posted','Cancelled','Reversed')),
    CONSTRAINT [CK_mfg_MaterialIssue__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed'))
);
GO

-- mfg.MaterialIssueLine: Issued lines (material consumption).
CREATE TABLE [mfg].[MaterialIssueLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [MaterialIssueId] bigint NOT NULL,
    [ProductionOrderMaterialId] bigint NOT NULL,
    [VariantId] bigint NOT NULL,
    [BatchId] bigint NULL,
    [UnitId] bigint NOT NULL,
    [Qty] decimal(18,4) NOT NULL,
    [BaseQty] decimal(18,4) NOT NULL,
    [UnitCost] decimal(18,4) NOT NULL CONSTRAINT [DF_mfg_MaterialIssueLine__UnitCost] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_mfg_MaterialIssueLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_mfg_MaterialIssueLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_mfg_MaterialIssueLine__Rule1] CHECK (Qty > 0 AND BaseQty > 0)
);
GO

-- mfg.ProductionReceipt: Finished goods received into stock from a production order.
CREATE TABLE [mfg].[ProductionReceipt] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ReceiptNo] nvarchar(30) NOT NULL,
    [ProductionOrderId] bigint NOT NULL,
    [WarehouseId] bigint NOT NULL,
    [ReceiptDate] date NOT NULL,
    [GoodQty] decimal(18,4) NOT NULL,
    [RejectedQty] decimal(18,4) NOT NULL CONSTRAINT [DF_mfg_ProductionReceipt__RejectedQty] DEFAULT (0),
    [BatchId] bigint NULL,
    [UnitCost] decimal(18,4) NOT NULL CONSTRAINT [DF_mfg_ProductionReceipt__UnitCost] DEFAULT (0),
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_mfg_ProductionReceipt__Status] DEFAULT ('Draft'),
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_mfg_ProductionReceipt__PostingStatus] DEFAULT ('NotPosted'),
    [JournalEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_mfg_ProductionReceipt__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_mfg_ProductionReceipt__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_mfg_ProductionReceipt] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_mfg_ProductionReceipt__Status] CHECK ([Status] IN ('Draft','Posted','Cancelled','Reversed')),
    CONSTRAINT [CK_mfg_ProductionReceipt__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_mfg_ProductionReceipt__Rule1] CHECK (GoodQty >= 0 AND RejectedQty >= 0)
);
GO

-- mfg.LabourLog: Labour time / piece-rate per operation, feeds costing and payroll.
CREATE TABLE [mfg].[LabourLog] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ProductionOrderId] bigint NOT NULL,
    [BomOperationId] bigint NULL,
    [OperationId] bigint NOT NULL,
    [WorkCenterId] bigint NOT NULL,
    [EmployeeId] bigint NOT NULL,
    [StartedAt] datetime2(3) NOT NULL,
    [EndedAt] datetime2(3) NULL,
    [Minutes] int NOT NULL CONSTRAINT [DF_mfg_LabourLog__Minutes] DEFAULT (0),
    [GoodQty] decimal(18,4) NOT NULL CONSTRAINT [DF_mfg_LabourLog__GoodQty] DEFAULT (0),
    [PieceRate] decimal(18,2) NOT NULL CONSTRAINT [DF_mfg_LabourLog__PieceRate] DEFAULT (0),
    [LabourCost] decimal(18,2) NOT NULL CONSTRAINT [DF_mfg_LabourLog__LabourCost] DEFAULT (0),
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_mfg_LabourLog__Status] DEFAULT ('Open'),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_mfg_LabourLog__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_mfg_LabourLog__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_mfg_LabourLog] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_mfg_LabourLog__Status] CHECK ([Status] IN ('Open','Closed','Approved','Paid')),
    CONSTRAINT [CK_mfg_LabourLog__Rule1] CHECK (EndedAt IS NULL OR EndedAt >= StartedAt)
);
GO

-- mfg.WastageRecord: Scrap, offcut, defect and damage with cost and optional recovery.
CREATE TABLE [mfg].[WastageRecord] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [WastageNo] nvarchar(30) NOT NULL,
    [ProductionOrderId] bigint NULL,
    [FactoryId] bigint NOT NULL,
    [WarehouseId] bigint NOT NULL,
    [VariantId] bigint NOT NULL,
    [BatchId] bigint NULL,
    [UnitId] bigint NOT NULL,
    [Qty] decimal(18,4) NOT NULL,
    [BaseQty] decimal(18,4) NOT NULL,
    [UnitCost] decimal(18,4) NOT NULL CONSTRAINT [DF_mfg_WastageRecord__UnitCost] DEFAULT (0),
    [TotalCost] decimal(18,2) NOT NULL CONSTRAINT [DF_mfg_WastageRecord__TotalCost] DEFAULT (0),
    [WastageType] varchar(30) NOT NULL CONSTRAINT [DF_mfg_WastageRecord__WastageType] DEFAULT ('Scrap'),
    [OperationId] bigint NULL,
    [IsRecoverable] bit NOT NULL CONSTRAINT [DF_mfg_WastageRecord__IsRecoverable] DEFAULT (0),
    [Reason] nvarchar(300) NULL,
    [WastageDate] date NOT NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_mfg_WastageRecord__Status] DEFAULT ('Draft'),
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_mfg_WastageRecord__PostingStatus] DEFAULT ('NotPosted'),
    [JournalEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_mfg_WastageRecord__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_mfg_WastageRecord__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_mfg_WastageRecord] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_mfg_WastageRecord__WastageType] CHECK ([WastageType] IN ('Scrap','Offcut','Defect','Damage','Spoilage')),
    CONSTRAINT [CK_mfg_WastageRecord__Status] CHECK ([Status] IN ('Draft','Posted','Reversed')),
    CONSTRAINT [CK_mfg_WastageRecord__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_mfg_WastageRecord__Rule1] CHECK (Qty > 0 AND BaseQty > 0)
);
GO

-- mfg.ProductionCostLine: Itemised production cost (material, labour, overhead, wastage, outsourced).
CREATE TABLE [mfg].[ProductionCostLine] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ProductionOrderId] bigint NOT NULL,
    [CostType] varchar(30) NOT NULL,
    [Description] nvarchar(200) NULL,
    [SourceType] nvarchar(40) NULL,
    [SourceId] bigint NULL,
    [Amount] decimal(18,2) NOT NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_mfg_ProductionCostLine__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_mfg_ProductionCostLine] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_mfg_ProductionCostLine__CostType] CHECK ([CostType] IN ('Material','Labour','Overhead','Wastage','Outsourced')),
    CONSTRAINT [CK_mfg_ProductionCostLine__Rule1] CHECK (Amount >= 0)
);
GO

-- qc.Checkpoint: Quality checkpoints / criteria.
CREATE TABLE [qc].[Checkpoint] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(20) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [NameBn] nvarchar(150) NULL,
    [AppliesTo] varchar(30) NOT NULL CONSTRAINT [DF_qc_Checkpoint__AppliesTo] DEFAULT ('All'),
    [CategoryId] bigint NULL,
    [OperationId] bigint NULL,
    [CriteriaText] nvarchar(500) NULL,
    [IsActive] bit NOT NULL CONSTRAINT [DF_qc_Checkpoint__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_qc_Checkpoint__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_qc_Checkpoint__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_qc_Checkpoint] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_qc_Checkpoint__AppliesTo] CHECK ([AppliesTo] IN ('Incoming','InProcess','Final','All'))
);
GO

-- qc.Inspection: Incoming, in-process and final inspections.
CREATE TABLE [qc].[Inspection] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [InspectionNo] nvarchar(30) NOT NULL,
    [InspectionType] varchar(30) NOT NULL,
    [InspectionDate] date NOT NULL,
    [VariantId] bigint NOT NULL,
    [ProductionOrderId] bigint NULL,
    [GoodsReceiptId] bigint NULL,
    [BatchId] bigint NULL,
    [InspectedQty] decimal(18,4) NOT NULL,
    [PassedQty] decimal(18,4) NOT NULL CONSTRAINT [DF_qc_Inspection__PassedQty] DEFAULT (0),
    [FailedQty] decimal(18,4) NOT NULL CONSTRAINT [DF_qc_Inspection__FailedQty] DEFAULT (0),
    [Result] varchar(30) NOT NULL CONSTRAINT [DF_qc_Inspection__Result] DEFAULT ('Pending'),
    [InspectorEmployeeId] bigint NULL,
    [Notes] nvarchar(500) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_qc_Inspection__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_qc_Inspection__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_qc_Inspection] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_qc_Inspection__InspectionType] CHECK ([InspectionType] IN ('Incoming','InProcess','Final')),
    CONSTRAINT [CK_qc_Inspection__Result] CHECK ([Result] IN ('Pending','Passed','Failed','Conditional')),
    CONSTRAINT [CK_qc_Inspection__Rule1] CHECK (PassedQty + FailedQty <= InspectedQty)
);
GO

-- qc.InspectionResult: Result per checkpoint.
CREATE TABLE [qc].[InspectionResult] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [InspectionId] bigint NOT NULL,
    [CheckpointId] bigint NOT NULL,
    [Result] varchar(30) NOT NULL,
    [MeasuredValue] nvarchar(100) NULL,
    [Remarks] nvarchar(300) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_qc_InspectionResult__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_qc_InspectionResult] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_qc_InspectionResult__Result] CHECK ([Result] IN ('Pass','Fail','NA'))
);
GO

-- ins.InstallmentPlan: Installment product definition: interest method, fees, late-fee and early-settlement rules.
CREATE TABLE [ins].[InstallmentPlan] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [Code] nvarchar(30) NOT NULL,
    [Name] nvarchar(150) NOT NULL,
    [NameBn] nvarchar(150) NULL,
    [InterestMethod] varchar(30) NOT NULL,
    [AnnualInterestRate] decimal(9,4) NOT NULL,
    [Frequency] varchar(30) NOT NULL CONSTRAINT [DF_ins_InstallmentPlan__Frequency] DEFAULT ('Monthly'),
    [MinInstallments] int NOT NULL CONSTRAINT [DF_ins_InstallmentPlan__MinInstallments] DEFAULT (1),
    [MaxInstallments] int NOT NULL,
    [MinDownPaymentPercent] decimal(9,4) NOT NULL CONSTRAINT [DF_ins_InstallmentPlan__MinDownPaymentPercent] DEFAULT (0),
    [ProcessingFeePercent] decimal(9,4) NOT NULL CONSTRAINT [DF_ins_InstallmentPlan__ProcessingFeePercent] DEFAULT (0),
    [ProcessingFeeFixed] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_InstallmentPlan__ProcessingFeeFixed] DEFAULT (0),
    [LateFeeType] varchar(30) NOT NULL CONSTRAINT [DF_ins_InstallmentPlan__LateFeeType] DEFAULT ('Fixed'),
    [LateFeeValue] decimal(18,4) NOT NULL CONSTRAINT [DF_ins_InstallmentPlan__LateFeeValue] DEFAULT (0),
    [LateFeeCap] decimal(18,2) NULL,
    [GraceDays] int NOT NULL CONSTRAINT [DF_ins_InstallmentPlan__GraceDays] DEFAULT (0),
    [EarlySettlementFeePercent] decimal(9,4) NOT NULL CONSTRAINT [DF_ins_InstallmentPlan__EarlySettlementFeePercent] DEFAULT (0),
    [InterestRebateOnEarlySettlement] bit NOT NULL CONSTRAINT [DF_ins_InstallmentPlan__InterestRebateOnEarlySettlement] DEFAULT (1),
    [IsActive] bit NOT NULL CONSTRAINT [DF_ins_InstallmentPlan__IsActive] DEFAULT (1),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_ins_InstallmentPlan__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_ins_InstallmentPlan__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_ins_InstallmentPlan] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_ins_InstallmentPlan__InterestMethod] CHECK ([InterestMethod] IN ('FlatRate','ReducingBalance')),
    CONSTRAINT [CK_ins_InstallmentPlan__Frequency] CHECK ([Frequency] IN ('Weekly','Biweekly','Monthly')),
    CONSTRAINT [CK_ins_InstallmentPlan__LateFeeType] CHECK ([LateFeeType] IN ('None','Fixed','FixedPerDay','PercentPerDay','PercentOfInstallment')),
    CONSTRAINT [CK_ins_InstallmentPlan__Rule1] CHECK (MaxInstallments >= MinInstallments),
    CONSTRAINT [CK_ins_InstallmentPlan__Rule2] CHECK (AnnualInterestRate >= 0)
);
GO

-- ins.Loan: Installment contract. Principal and interest tracked in separate columns.
CREATE TABLE [ins].[Loan] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [LoanNo] nvarchar(30) NOT NULL,
    [BranchId] bigint NOT NULL,
    [CustomerId] bigint NOT NULL,
    [SalesInvoiceId] bigint NULL,
    [PlanId] bigint NOT NULL,
    [ContractDate] date NOT NULL,
    [SalePrice] decimal(18,2) NOT NULL,
    [DownPayment] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_Loan__DownPayment] DEFAULT (0),
    [FinancedPrincipal] decimal(18,2) NOT NULL,
    [InterestMethod] varchar(30) NOT NULL,
    [AnnualInterestRate] decimal(9,4) NOT NULL,
    [Frequency] varchar(30) NOT NULL,
    [NumberOfInstallments] int NOT NULL,
    [FirstDueDate] date NOT NULL,
    [MaturityDate] date NOT NULL,
    [ProcessingFee] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_Loan__ProcessingFee] DEFAULT (0),
    [TotalInterest] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_Loan__TotalInterest] DEFAULT (0),
    [TotalPayable] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_Loan__TotalPayable] DEFAULT (0),
    [InstallmentAmount] decimal(18,2) NOT NULL,
    [ScheduleRevision] int NOT NULL CONSTRAINT [DF_ins_Loan__ScheduleRevision] DEFAULT (1),
    [PrincipalOutstanding] decimal(18,2) NOT NULL,
    [InterestOutstanding] decimal(18,2) NOT NULL,
    [LateFeeOutstanding] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_Loan__LateFeeOutstanding] DEFAULT (0),
    [AdvanceBalance] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_Loan__AdvanceBalance] DEFAULT (0),
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_ins_Loan__Status] DEFAULT ('Draft'),
    [ActivatedAt] datetime2(3) NULL,
    [ClosedAt] datetime2(3) NULL,
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_ins_Loan__PostingStatus] DEFAULT ('NotPosted'),
    [BookingJournalEntryId] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_ins_Loan__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_ins_Loan__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_ins_Loan] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_ins_Loan__InterestMethod] CHECK ([InterestMethod] IN ('FlatRate','ReducingBalance')),
    CONSTRAINT [CK_ins_Loan__Frequency] CHECK ([Frequency] IN ('Weekly','Biweekly','Monthly')),
    CONSTRAINT [CK_ins_Loan__Status] CHECK ([Status] IN ('Draft','Active','Completed','EarlySettled','Defaulted','Rescheduled','Cancelled','WrittenOff')),
    CONSTRAINT [CK_ins_Loan__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_ins_Loan__Rule1] CHECK (FinancedPrincipal > 0 AND FinancedPrincipal <= SalePrice),
    CONSTRAINT [CK_ins_Loan__Rule2] CHECK (DownPayment >= 0),
    CONSTRAINT [CK_ins_Loan__Rule3] CHECK (MaturityDate >= FirstDueDate),
    CONSTRAINT [CK_ins_Loan__Rule4] CHECK (PrincipalOutstanding >= 0 AND InterestOutstanding >= 0 AND LateFeeOutstanding >= 0 AND AdvanceBalance >= 0),
    CONSTRAINT [CK_ins_Loan__Rule5] CHECK (NumberOfInstallments > 0)
);
GO

-- ins.LoanGuarantor: Guarantors with KYC data per loan.
CREATE TABLE [ins].[LoanGuarantor] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [LoanId] bigint NOT NULL,
    [Seq] tinyint NOT NULL CONSTRAINT [DF_ins_LoanGuarantor__Seq] DEFAULT (1),
    [CustomerId] bigint NULL,
    [FullName] nvarchar(150) NOT NULL,
    [FatherName] nvarchar(150) NULL,
    [NationalIdEncrypted] varbinary(256) NULL,
    [NationalIdLast4] nvarchar(4) NULL,
    [Phone] nvarchar(30) NULL,
    [Relationship] nvarchar(60) NULL,
    [Occupation] nvarchar(150) NULL,
    [Address] nvarchar(400) NULL,
    [PhotoPath] nvarchar(300) NULL,
    [NidPath] nvarchar(300) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_ins_LoanGuarantor__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_ins_LoanGuarantor__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_ins_LoanGuarantor] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- ins.InstallmentSchedule: Installment rows per schedule revision with principal / interest / late-fee components.
CREATE TABLE [ins].[InstallmentSchedule] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [LoanId] bigint NOT NULL,
    [ScheduleRevision] int NOT NULL CONSTRAINT [DF_ins_InstallmentSchedule__ScheduleRevision] DEFAULT (1),
    [InstallmentNo] int NOT NULL,
    [DueDate] date NOT NULL,
    [OpeningPrincipal] decimal(18,2) NOT NULL,
    [PrincipalDue] decimal(18,2) NOT NULL,
    [InterestDue] decimal(18,2) NOT NULL,
    [TotalDue] AS (PrincipalDue+InterestDue) PERSISTED,
    [PrincipalPaid] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_InstallmentSchedule__PrincipalPaid] DEFAULT (0),
    [InterestPaid] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_InstallmentSchedule__InterestPaid] DEFAULT (0),
    [LateFeeAssessed] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_InstallmentSchedule__LateFeeAssessed] DEFAULT (0),
    [LateFeePaid] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_InstallmentSchedule__LateFeePaid] DEFAULT (0),
    [LateFeeWaived] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_InstallmentSchedule__LateFeeWaived] DEFAULT (0),
    [ClosingPrincipal] decimal(18,2) NOT NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_ins_InstallmentSchedule__Status] DEFAULT ('Pending'),
    [PaidDate] date NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_ins_InstallmentSchedule__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_ins_InstallmentSchedule] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_ins_InstallmentSchedule__Status] CHECK ([Status] IN ('Pending','Partial','Paid','Overdue','Waived','Superseded','Settled')),
    CONSTRAINT [CK_ins_InstallmentSchedule__Rule1] CHECK (PrincipalDue >= 0 AND InterestDue >= 0),
    CONSTRAINT [CK_ins_InstallmentSchedule__Rule2] CHECK (PrincipalPaid BETWEEN 0 AND PrincipalDue),
    CONSTRAINT [CK_ins_InstallmentSchedule__Rule3] CHECK (InterestPaid BETWEEN 0 AND InterestDue),
    CONSTRAINT [CK_ins_InstallmentSchedule__Rule4] CHECK (LateFeePaid + LateFeeWaived <= LateFeeAssessed)
);
GO

-- ins.LoanCollection: Collection posted against a receipt, split into late fee / interest / principal / advance.
CREATE TABLE [ins].[LoanCollection] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [CollectionNo] nvarchar(30) NOT NULL,
    [LoanId] bigint NOT NULL,
    [ReceiptId] bigint NOT NULL,
    [CollectionDate] date NOT NULL,
    [Amount] decimal(18,2) NOT NULL,
    [LateFeeAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_LoanCollection__LateFeeAmount] DEFAULT (0),
    [InterestAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_LoanCollection__InterestAmount] DEFAULT (0),
    [PrincipalAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_LoanCollection__PrincipalAmount] DEFAULT (0),
    [AdvanceAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_LoanCollection__AdvanceAmount] DEFAULT (0),
    [CollectedByEmployeeId] bigint NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_ins_LoanCollection__Status] DEFAULT ('Draft'),
    [PostingStatus] varchar(30) NOT NULL CONSTRAINT [DF_ins_LoanCollection__PostingStatus] DEFAULT ('NotPosted'),
    [JournalEntryId] bigint NULL,
    [PostedAt] datetime2(3) NULL,
    [PostedBy] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_ins_LoanCollection__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_ins_LoanCollection__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_ins_LoanCollection] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_ins_LoanCollection__Status] CHECK ([Status] IN ('Draft','Posted','Reversed')),
    CONSTRAINT [CK_ins_LoanCollection__PostingStatus] CHECK ([PostingStatus] IN ('NotPosted','Posted','Reversed')),
    CONSTRAINT [CK_ins_LoanCollection__Rule1] CHECK (Amount > 0),
    CONSTRAINT [CK_ins_LoanCollection__Rule2] CHECK (Amount = LateFeeAmount + InterestAmount + PrincipalAmount + AdvanceAmount)
);
GO

-- ins.CollectionAllocation: How a collection was applied across installments (oldest due first).
CREATE TABLE [ins].[CollectionAllocation] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [CollectionId] bigint NOT NULL,
    [ScheduleId] bigint NOT NULL,
    [LateFeeAllocated] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_CollectionAllocation__LateFeeAllocated] DEFAULT (0),
    [InterestAllocated] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_CollectionAllocation__InterestAllocated] DEFAULT (0),
    [PrincipalAllocated] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_CollectionAllocation__PrincipalAllocated] DEFAULT (0),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_ins_CollectionAllocation__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_ins_CollectionAllocation] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_ins_CollectionAllocation__Rule1] CHECK (LateFeeAllocated >= 0 AND InterestAllocated >= 0 AND PrincipalAllocated >= 0)
);
GO

-- ins.LateFeeCharge: Late fees assessed per installment and assessment date (idempotent).
CREATE TABLE [ins].[LateFeeCharge] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [LoanId] bigint NOT NULL,
    [ScheduleId] bigint NOT NULL,
    [AssessmentDate] date NOT NULL,
    [DaysLate] int NOT NULL,
    [Amount] decimal(18,2) NOT NULL,
    [PaidAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_LateFeeCharge__PaidAmount] DEFAULT (0),
    [WaivedAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_LateFeeCharge__WaivedAmount] DEFAULT (0),
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_ins_LateFeeCharge__Status] DEFAULT ('Open'),
    [JournalEntryId] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_ins_LateFeeCharge__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_ins_LateFeeCharge] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_ins_LateFeeCharge__Status] CHECK ([Status] IN ('Open','Paid','Waived','Reversed')),
    CONSTRAINT [CK_ins_LateFeeCharge__Rule1] CHECK (Amount > 0 AND PaidAmount + WaivedAmount <= Amount)
);
GO

-- ins.LoanAdvanceTransaction: Ledger of advance (prepaid) balances per loan.
CREATE TABLE [ins].[LoanAdvanceTransaction] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [LoanId] bigint NOT NULL,
    [TransactionDate] date NOT NULL,
    [TransactionType] varchar(30) NOT NULL,
    [Amount] decimal(18,2) NOT NULL,
    [CollectionId] bigint NULL,
    [Notes] nvarchar(300) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_ins_LoanAdvanceTransaction__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    CONSTRAINT [PK_ins_LoanAdvanceTransaction] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_ins_LoanAdvanceTransaction__TransactionType] CHECK ([TransactionType] IN ('Received','Applied','Refunded')),
    CONSTRAINT [CK_ins_LoanAdvanceTransaction__Rule1] CHECK (Amount > 0)
);
GO

-- ins.EarlySettlement: Early settlement quote and posting: rebate, fee and total payoff.
CREATE TABLE [ins].[EarlySettlement] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [LoanId] bigint NOT NULL,
    [SettlementDate] date NOT NULL,
    [OutstandingPrincipal] decimal(18,2) NOT NULL,
    [AccruedInterest] decimal(18,2) NOT NULL,
    [InterestRebate] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_EarlySettlement__InterestRebate] DEFAULT (0),
    [SettlementFee] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_EarlySettlement__SettlementFee] DEFAULT (0),
    [LateFeesDue] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_EarlySettlement__LateFeesDue] DEFAULT (0),
    [AdvanceApplied] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_EarlySettlement__AdvanceApplied] DEFAULT (0),
    [TotalSettlementAmount] decimal(18,2) NOT NULL,
    [CollectionId] bigint NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_ins_EarlySettlement__Status] DEFAULT ('Quoted'),
    [QuoteValidUntil] date NULL,
    [JournalEntryId] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_ins_EarlySettlement__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_ins_EarlySettlement__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_ins_EarlySettlement] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_ins_EarlySettlement__Status] CHECK ([Status] IN ('Quoted','Confirmed','Posted','Cancelled','Reversed'))
);
GO

-- ins.LoanAdjustment: Waivers, write-offs, reschedules and corrections with approval.
CREATE TABLE [ins].[LoanAdjustment] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [LoanId] bigint NOT NULL,
    [AdjustmentDate] date NOT NULL,
    [AdjustmentType] varchar(30) NOT NULL,
    [PrincipalAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_LoanAdjustment__PrincipalAmount] DEFAULT (0),
    [InterestAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_LoanAdjustment__InterestAmount] DEFAULT (0),
    [LateFeeAmount] decimal(18,2) NOT NULL CONSTRAINT [DF_ins_LoanAdjustment__LateFeeAmount] DEFAULT (0),
    [Reason] nvarchar(500) NOT NULL,
    [ApprovedBy] bigint NULL,
    [ApprovedAt] datetime2(3) NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_ins_LoanAdjustment__Status] DEFAULT ('Pending'),
    [JournalEntryId] bigint NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_ins_LoanAdjustment__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_ins_LoanAdjustment__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_ins_LoanAdjustment] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_ins_LoanAdjustment__AdjustmentType] CHECK ([AdjustmentType] IN ('LateFeeWaiver','InterestWaiver','PrincipalWriteOff','Reschedule','Correction')),
    CONSTRAINT [CK_ins_LoanAdjustment__Status] CHECK ([Status] IN ('Pending','Approved','Posted','Rejected','Reversed'))
);
GO

-- sys.CompanySetting: Company / branch level settings (key-value).
CREATE TABLE [sys].[CompanySetting] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [BranchId] bigint NULL,
    [SettingKey] nvarchar(100) NOT NULL,
    [SettingValue] nvarchar(2000) NULL,
    [ValueType] varchar(30) NOT NULL CONSTRAINT [DF_sys_CompanySetting__ValueType] DEFAULT ('String'),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sys_CompanySetting__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_sys_CompanySetting] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sys_CompanySetting__ValueType] CHECK ([ValueType] IN ('String','Number','Bool','Json','Date'))
);
GO

-- sys.NumberSequence: Document numbering per type, branch and period; incremented inside the posting transaction.
CREATE TABLE [sys].[NumberSequence] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [DocType] nvarchar(40) NOT NULL,
    [BranchId] bigint NULL,
    [PeriodKey] nvarchar(10) NOT NULL,
    [Prefix] nvarchar(20) NULL,
    [NextNumber] bigint NOT NULL CONSTRAINT [DF_sys_NumberSequence__NextNumber] DEFAULT (1),
    [Padding] tinyint NOT NULL CONSTRAINT [DF_sys_NumberSequence__Padding] DEFAULT (6),
    [ResetPolicy] varchar(30) NOT NULL CONSTRAINT [DF_sys_NumberSequence__ResetPolicy] DEFAULT ('FiscalYear'),
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sys_NumberSequence__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [RowVersion] rowversion,
    CONSTRAINT [PK_sys_NumberSequence] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sys_NumberSequence__ResetPolicy] CHECK ([ResetPolicy] IN ('Never','Yearly','FiscalYear','Monthly'))
);
GO

-- sys.Translation: Company overrides of UI labels (Bangla / English).
CREATE TABLE [sys].[Translation] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [ResourceKey] nvarchar(150) NOT NULL,
    [Locale] nvarchar(10) NOT NULL,
    [Text] nvarchar(1000) NOT NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sys_Translation__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    CONSTRAINT [PK_sys_Translation] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- sys.AuditLog: Who changed what and when (append-only; partition by month when large).
CREATE TABLE [sys].[AuditLog] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NULL,
    [BranchId] bigint NULL,
    [UserId] bigint NULL,
    [Action] nvarchar(40) NOT NULL,
    [EntityName] nvarchar(100) NOT NULL,
    [EntityId] nvarchar(64) NULL,
    [OldValues] nvarchar(max) NULL,
    [NewValues] nvarchar(max) NULL,
    [IpAddress] varchar(45) NULL,
    [CorrelationId] varchar(36) NULL,
    [OccurredAt] datetime2(3) NOT NULL CONSTRAINT [DF_sys_AuditLog__OccurredAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_sys_AuditLog] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sys_AuditLog__OldValues_Json] CHECK ([OldValues] IS NULL OR ISJSON([OldValues]) = 1),
    CONSTRAINT [CK_sys_AuditLog__NewValues_Json] CHECK ([NewValues] IS NULL OR ISJSON([NewValues]) = 1)
);
GO

-- sys.IdempotencyKey: API idempotency records to stop duplicate submissions.
CREATE TABLE [sys].[IdempotencyKey] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [KeyValue] nvarchar(100) NOT NULL,
    [Endpoint] nvarchar(200) NOT NULL,
    [RequestHash] varchar(64) NOT NULL,
    [ResponseStatusCode] int NULL,
    [ResponseBody] nvarchar(max) NULL,
    [ExpiresAt] datetime2(3) NOT NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sys_IdempotencyKey__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    CONSTRAINT [PK_sys_IdempotencyKey] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- sys.Attachment: Generic file attachments (NID scans, designs, delivery proof).
CREATE TABLE [sys].[Attachment] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [CompanyId] bigint NOT NULL,
    [EntityName] nvarchar(100) NOT NULL,
    [EntityId] bigint NOT NULL,
    [FileName] nvarchar(260) NOT NULL,
    [ContentType] nvarchar(100) NOT NULL,
    [FileSizeBytes] bigint NOT NULL,
    [StoragePath] nvarchar(500) NOT NULL,
    [Sha256] varchar(64) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sys_Attachment__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    [UpdatedAt] datetime2(3) NULL,
    [UpdatedBy] bigint NULL,
    [IsDeleted] bit NOT NULL CONSTRAINT [DF_sys_Attachment__IsDeleted] DEFAULT (0),
    [DeletedAt] datetime2(3) NULL,
    [DeletedBy] bigint NULL,
    CONSTRAINT [PK_sys_Attachment] PRIMARY KEY CLUSTERED ([Id])
);
GO

-- sys.BackupJob: Backup runs and verification status (platform level).
CREATE TABLE [sys].[BackupJob] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [BackupType] varchar(30) NOT NULL,
    [Status] varchar(30) NOT NULL,
    [FilePath] nvarchar(500) NULL,
    [SizeBytes] bigint NULL,
    [StartedAt] datetime2(3) NOT NULL,
    [CompletedAt] datetime2(3) NULL,
    [RequestedBy] bigint NULL,
    [ErrorMessage] nvarchar(1000) NULL,
    [VerifiedAt] datetime2(3) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sys_BackupJob__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    CONSTRAINT [PK_sys_BackupJob] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sys_BackupJob__BackupType] CHECK ([BackupType] IN ('Full','Differential','Log')),
    CONSTRAINT [CK_sys_BackupJob__Status] CHECK ([Status] IN ('Running','Succeeded','Failed','Verified'))
);
GO

-- sys.RestoreRequest: Restore requests that require a second approver.
CREATE TABLE [sys].[RestoreRequest] (
    [Id] bigint IDENTITY(1,1) NOT NULL,
    [BackupJobId] bigint NOT NULL,
    [Status] varchar(30) NOT NULL CONSTRAINT [DF_sys_RestoreRequest__Status] DEFAULT ('Requested'),
    [RequestedBy] bigint NOT NULL,
    [ApprovedBy] bigint NULL,
    [ApprovedAt] datetime2(3) NULL,
    [ExecutedAt] datetime2(3) NULL,
    [Notes] nvarchar(500) NULL,
    [CreatedAt] datetime2(3) NOT NULL CONSTRAINT [DF_sys_RestoreRequest__CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] bigint NULL,
    CONSTRAINT [PK_sys_RestoreRequest] PRIMARY KEY CLUSTERED ([Id]),
    CONSTRAINT [CK_sys_RestoreRequest__Status] CHECK ([Status] IN ('Requested','Approved','Rejected','Executed','Failed'))
);
GO

-- ============================================================ 3. FOREIGN KEYS
-- Between company-scoped tables every FK is composite (CompanyId, X) -> parent (CompanyId, Id), so a row can never
-- reference another company's data. Nullable FK columns are simply not checked while NULL.
ALTER TABLE [core].[GeoDistrict] WITH CHECK ADD CONSTRAINT [FK_core_GeoDistrict__DivisionId] FOREIGN KEY ([DivisionId]) REFERENCES [core].[GeoDivision] ([Id]);
ALTER TABLE [core].[GeoUpazila] WITH CHECK ADD CONSTRAINT [FK_core_GeoUpazila__DistrictId] FOREIGN KEY ([DistrictId]) REFERENCES [core].[GeoDistrict] ([Id]);
ALTER TABLE [core].[ExchangeRate] WITH CHECK ADD CONSTRAINT [FK_core_ExchangeRate__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [core].[ExchangeRate] WITH CHECK ADD CONSTRAINT [FK_core_ExchangeRate__FromCurrencyId] FOREIGN KEY ([FromCurrencyId]) REFERENCES [core].[Currency] ([Id]);
ALTER TABLE [core].[ExchangeRate] WITH CHECK ADD CONSTRAINT [FK_core_ExchangeRate__ToCurrencyId] FOREIGN KEY ([ToCurrencyId]) REFERENCES [core].[Currency] ([Id]);
ALTER TABLE [org].[BusinessTypeFeature] WITH CHECK ADD CONSTRAINT [FK_org_BusinessTypeFeature__BusinessTypeId] FOREIGN KEY ([BusinessTypeId]) REFERENCES [org].[BusinessType] ([Id]);
ALTER TABLE [org].[BusinessTypeFeature] WITH CHECK ADD CONSTRAINT [FK_org_BusinessTypeFeature__FeatureId] FOREIGN KEY ([FeatureId]) REFERENCES [org].[Feature] ([Id]);
ALTER TABLE [org].[Company] WITH CHECK ADD CONSTRAINT [FK_org_Company__BaseCurrencyId] FOREIGN KEY ([BaseCurrencyId]) REFERENCES [core].[Currency] ([Id]);
ALTER TABLE [org].[Company] WITH CHECK ADD CONSTRAINT [FK_org_Company__DistrictId] FOREIGN KEY ([DistrictId]) REFERENCES [core].[GeoDistrict] ([Id]);
ALTER TABLE [org].[CompanyBusinessProfile] WITH CHECK ADD CONSTRAINT [FK_org_CompanyBusinessProfile__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [org].[CompanyBusinessProfile] WITH CHECK ADD CONSTRAINT [FK_org_CompanyBusinessProfile__BusinessTypeId] FOREIGN KEY ([BusinessTypeId]) REFERENCES [org].[BusinessType] ([Id]);
ALTER TABLE [org].[CompanyFeature] WITH CHECK ADD CONSTRAINT [FK_org_CompanyFeature__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [org].[CompanyFeature] WITH CHECK ADD CONSTRAINT [FK_org_CompanyFeature__FeatureId] FOREIGN KEY ([FeatureId]) REFERENCES [org].[Feature] ([Id]);
ALTER TABLE [org].[Branch] WITH CHECK ADD CONSTRAINT [FK_org_Branch__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [org].[Branch] WITH CHECK ADD CONSTRAINT [FK_org_Branch__DistrictId] FOREIGN KEY ([DistrictId]) REFERENCES [core].[GeoDistrict] ([Id]);
ALTER TABLE [org].[Branch] WITH CHECK ADD CONSTRAINT [FK_org_Branch__ManagerEmployeeId] FOREIGN KEY ([CompanyId], [ManagerEmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [org].[Factory] WITH CHECK ADD CONSTRAINT [FK_org_Factory__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [org].[Factory] WITH CHECK ADD CONSTRAINT [FK_org_Factory__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [org].[Factory] WITH CHECK ADD CONSTRAINT [FK_org_Factory__ManagerEmployeeId] FOREIGN KEY ([CompanyId], [ManagerEmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [org].[Warehouse] WITH CHECK ADD CONSTRAINT [FK_org_Warehouse__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [org].[Warehouse] WITH CHECK ADD CONSTRAINT [FK_org_Warehouse__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [org].[Warehouse] WITH CHECK ADD CONSTRAINT [FK_org_Warehouse__FactoryId] FOREIGN KEY ([CompanyId], [FactoryId]) REFERENCES [org].[Factory] ([CompanyId], [Id]);
ALTER TABLE [sec].[User] WITH CHECK ADD CONSTRAINT [FK_sec_User__DefaultCompanyId] FOREIGN KEY ([DefaultCompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sec].[UserCompany] WITH CHECK ADD CONSTRAINT [FK_sec_UserCompany__UserId] FOREIGN KEY ([UserId]) REFERENCES [sec].[User] ([Id]);
ALTER TABLE [sec].[UserCompany] WITH CHECK ADD CONSTRAINT [FK_sec_UserCompany__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sec].[Role] WITH CHECK ADD CONSTRAINT [FK_sec_Role__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sec].[Permission] WITH CHECK ADD CONSTRAINT [FK_sec_Permission__FeatureId] FOREIGN KEY ([FeatureId]) REFERENCES [org].[Feature] ([Id]);
ALTER TABLE [sec].[RolePermission] WITH CHECK ADD CONSTRAINT [FK_sec_RolePermission__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sec].[RolePermission] WITH CHECK ADD CONSTRAINT [FK_sec_RolePermission__RoleId] FOREIGN KEY ([CompanyId], [RoleId]) REFERENCES [sec].[Role] ([CompanyId], [Id]);
ALTER TABLE [sec].[RolePermission] WITH CHECK ADD CONSTRAINT [FK_sec_RolePermission__PermissionId] FOREIGN KEY ([PermissionId]) REFERENCES [sec].[Permission] ([Id]);
ALTER TABLE [sec].[UserRole] WITH CHECK ADD CONSTRAINT [FK_sec_UserRole__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sec].[UserRole] WITH CHECK ADD CONSTRAINT [FK_sec_UserRole__UserId] FOREIGN KEY ([UserId]) REFERENCES [sec].[User] ([Id]);
ALTER TABLE [sec].[UserRole] WITH CHECK ADD CONSTRAINT [FK_sec_UserRole__RoleId] FOREIGN KEY ([CompanyId], [RoleId]) REFERENCES [sec].[Role] ([CompanyId], [Id]);
ALTER TABLE [sec].[UserBranchAccess] WITH CHECK ADD CONSTRAINT [FK_sec_UserBranchAccess__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sec].[UserBranchAccess] WITH CHECK ADD CONSTRAINT [FK_sec_UserBranchAccess__UserId] FOREIGN KEY ([UserId]) REFERENCES [sec].[User] ([Id]);
ALTER TABLE [sec].[UserBranchAccess] WITH CHECK ADD CONSTRAINT [FK_sec_UserBranchAccess__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [sec].[RefreshToken] WITH CHECK ADD CONSTRAINT [FK_sec_RefreshToken__UserId] FOREIGN KEY ([UserId]) REFERENCES [sec].[User] ([Id]);
ALTER TABLE [sec].[RefreshToken] WITH CHECK ADD CONSTRAINT [FK_sec_RefreshToken__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sec].[LoginHistory] WITH CHECK ADD CONSTRAINT [FK_sec_LoginHistory__UserId] FOREIGN KEY ([UserId]) REFERENCES [sec].[User] ([Id]);
ALTER TABLE [sec].[LoginHistory] WITH CHECK ADD CONSTRAINT [FK_sec_LoginHistory__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cat].[Unit] WITH CHECK ADD CONSTRAINT [FK_cat_Unit__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cat].[UnitConversion] WITH CHECK ADD CONSTRAINT [FK_cat_UnitConversion__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cat].[UnitConversion] WITH CHECK ADD CONSTRAINT [FK_cat_UnitConversion__FromUnitId] FOREIGN KEY ([CompanyId], [FromUnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [cat].[UnitConversion] WITH CHECK ADD CONSTRAINT [FK_cat_UnitConversion__ToUnitId] FOREIGN KEY ([CompanyId], [ToUnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [cat].[Brand] WITH CHECK ADD CONSTRAINT [FK_cat_Brand__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cat].[Category] WITH CHECK ADD CONSTRAINT [FK_cat_Category__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cat].[Category] WITH CHECK ADD CONSTRAINT [FK_cat_Category__ParentId] FOREIGN KEY ([CompanyId], [ParentId]) REFERENCES [cat].[Category] ([CompanyId], [Id]);
ALTER TABLE [cat].[TaxRate] WITH CHECK ADD CONSTRAINT [FK_cat_TaxRate__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cat].[Product] WITH CHECK ADD CONSTRAINT [FK_cat_Product__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cat].[Product] WITH CHECK ADD CONSTRAINT [FK_cat_Product__CategoryId] FOREIGN KEY ([CompanyId], [CategoryId]) REFERENCES [cat].[Category] ([CompanyId], [Id]);
ALTER TABLE [cat].[Product] WITH CHECK ADD CONSTRAINT [FK_cat_Product__BrandId] FOREIGN KEY ([CompanyId], [BrandId]) REFERENCES [cat].[Brand] ([CompanyId], [Id]);
ALTER TABLE [cat].[Product] WITH CHECK ADD CONSTRAINT [FK_cat_Product__BaseUnitId] FOREIGN KEY ([CompanyId], [BaseUnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [cat].[Product] WITH CHECK ADD CONSTRAINT [FK_cat_Product__DefaultPurchaseUnitId] FOREIGN KEY ([CompanyId], [DefaultPurchaseUnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [cat].[Product] WITH CHECK ADD CONSTRAINT [FK_cat_Product__DefaultSalesUnitId] FOREIGN KEY ([CompanyId], [DefaultSalesUnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [cat].[Product] WITH CHECK ADD CONSTRAINT [FK_cat_Product__TaxRateId] FOREIGN KEY ([CompanyId], [TaxRateId]) REFERENCES [cat].[TaxRate] ([CompanyId], [Id]);
ALTER TABLE [cat].[ProductAttribute] WITH CHECK ADD CONSTRAINT [FK_cat_ProductAttribute__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cat].[ProductAttributeValue] WITH CHECK ADD CONSTRAINT [FK_cat_ProductAttributeValue__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cat].[ProductAttributeValue] WITH CHECK ADD CONSTRAINT [FK_cat_ProductAttributeValue__AttributeId] FOREIGN KEY ([CompanyId], [AttributeId]) REFERENCES [cat].[ProductAttribute] ([CompanyId], [Id]);
ALTER TABLE [cat].[ProductVariant] WITH CHECK ADD CONSTRAINT [FK_cat_ProductVariant__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cat].[ProductVariant] WITH CHECK ADD CONSTRAINT [FK_cat_ProductVariant__ProductId] FOREIGN KEY ([CompanyId], [ProductId]) REFERENCES [cat].[Product] ([CompanyId], [Id]);
ALTER TABLE [cat].[ProductVariantAttribute] WITH CHECK ADD CONSTRAINT [FK_cat_ProductVariantAttribute__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cat].[ProductVariantAttribute] WITH CHECK ADD CONSTRAINT [FK_cat_ProductVariantAttribute__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [cat].[ProductVariantAttribute] WITH CHECK ADD CONSTRAINT [FK_cat_ProductVariantAttribute__AttributeId] FOREIGN KEY ([CompanyId], [AttributeId]) REFERENCES [cat].[ProductAttribute] ([CompanyId], [Id]);
ALTER TABLE [cat].[ProductVariantAttribute] WITH CHECK ADD CONSTRAINT [FK_cat_ProductVariantAttribute__AttributeValueId] FOREIGN KEY ([CompanyId], [AttributeValueId]) REFERENCES [cat].[ProductAttributeValue] ([CompanyId], [Id]);
ALTER TABLE [cat].[ProductUnit] WITH CHECK ADD CONSTRAINT [FK_cat_ProductUnit__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cat].[ProductUnit] WITH CHECK ADD CONSTRAINT [FK_cat_ProductUnit__ProductId] FOREIGN KEY ([CompanyId], [ProductId]) REFERENCES [cat].[Product] ([CompanyId], [Id]);
ALTER TABLE [cat].[ProductUnit] WITH CHECK ADD CONSTRAINT [FK_cat_ProductUnit__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [cat].[ProductBarcode] WITH CHECK ADD CONSTRAINT [FK_cat_ProductBarcode__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cat].[ProductBarcode] WITH CHECK ADD CONSTRAINT [FK_cat_ProductBarcode__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [cat].[ProductBarcode] WITH CHECK ADD CONSTRAINT [FK_cat_ProductBarcode__ProductUnitId] FOREIGN KEY ([CompanyId], [ProductUnitId]) REFERENCES [cat].[ProductUnit] ([CompanyId], [Id]);
ALTER TABLE [acc].[FiscalYear] WITH CHECK ADD CONSTRAINT [FK_acc_FiscalYear__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [acc].[FiscalPeriod] WITH CHECK ADD CONSTRAINT [FK_acc_FiscalPeriod__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [acc].[FiscalPeriod] WITH CHECK ADD CONSTRAINT [FK_acc_FiscalPeriod__FiscalYearId] FOREIGN KEY ([CompanyId], [FiscalYearId]) REFERENCES [acc].[FiscalYear] ([CompanyId], [Id]);
ALTER TABLE [acc].[Account] WITH CHECK ADD CONSTRAINT [FK_acc_Account__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [acc].[Account] WITH CHECK ADD CONSTRAINT [FK_acc_Account__ParentId] FOREIGN KEY ([CompanyId], [ParentId]) REFERENCES [acc].[Account] ([CompanyId], [Id]);
ALTER TABLE [acc].[Account] WITH CHECK ADD CONSTRAINT [FK_acc_Account__CurrencyId] FOREIGN KEY ([CurrencyId]) REFERENCES [core].[Currency] ([Id]);
ALTER TABLE [acc].[CostCenter] WITH CHECK ADD CONSTRAINT [FK_acc_CostCenter__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [acc].[CostCenter] WITH CHECK ADD CONSTRAINT [FK_acc_CostCenter__ParentId] FOREIGN KEY ([CompanyId], [ParentId]) REFERENCES [acc].[CostCenter] ([CompanyId], [Id]);
ALTER TABLE [acc].[AccountMapping] WITH CHECK ADD CONSTRAINT [FK_acc_AccountMapping__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [acc].[AccountMapping] WITH CHECK ADD CONSTRAINT [FK_acc_AccountMapping__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [acc].[AccountMapping] WITH CHECK ADD CONSTRAINT [FK_acc_AccountMapping__CategoryId] FOREIGN KEY ([CompanyId], [CategoryId]) REFERENCES [cat].[Category] ([CompanyId], [Id]);
ALTER TABLE [acc].[AccountMapping] WITH CHECK ADD CONSTRAINT [FK_acc_AccountMapping__PaymentMethodId] FOREIGN KEY ([CompanyId], [PaymentMethodId]) REFERENCES [pay].[PaymentMethod] ([CompanyId], [Id]);
ALTER TABLE [acc].[AccountMapping] WITH CHECK ADD CONSTRAINT [FK_acc_AccountMapping__AccountId] FOREIGN KEY ([CompanyId], [AccountId]) REFERENCES [acc].[Account] ([CompanyId], [Id]);
ALTER TABLE [acc].[JournalEntry] WITH CHECK ADD CONSTRAINT [FK_acc_JournalEntry__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [acc].[JournalEntry] WITH CHECK ADD CONSTRAINT [FK_acc_JournalEntry__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [acc].[JournalEntry] WITH CHECK ADD CONSTRAINT [FK_acc_JournalEntry__FiscalPeriodId] FOREIGN KEY ([CompanyId], [FiscalPeriodId]) REFERENCES [acc].[FiscalPeriod] ([CompanyId], [Id]);
ALTER TABLE [acc].[JournalEntry] WITH CHECK ADD CONSTRAINT [FK_acc_JournalEntry__CurrencyId] FOREIGN KEY ([CurrencyId]) REFERENCES [core].[Currency] ([Id]);
ALTER TABLE [acc].[JournalEntry] WITH CHECK ADD CONSTRAINT [FK_acc_JournalEntry__ReversalOfEntryId] FOREIGN KEY ([CompanyId], [ReversalOfEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [acc].[JournalEntry] WITH CHECK ADD CONSTRAINT [FK_acc_JournalEntry__ReversedByEntryId] FOREIGN KEY ([CompanyId], [ReversedByEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [acc].[JournalLine] WITH CHECK ADD CONSTRAINT [FK_acc_JournalLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [acc].[JournalLine] WITH CHECK ADD CONSTRAINT [FK_acc_JournalLine__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [acc].[JournalLine] WITH CHECK ADD CONSTRAINT [FK_acc_JournalLine__AccountId] FOREIGN KEY ([CompanyId], [AccountId]) REFERENCES [acc].[Account] ([CompanyId], [Id]);
ALTER TABLE [acc].[JournalLine] WITH CHECK ADD CONSTRAINT [FK_acc_JournalLine__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [acc].[JournalLine] WITH CHECK ADD CONSTRAINT [FK_acc_JournalLine__CostCenterId] FOREIGN KEY ([CompanyId], [CostCenterId]) REFERENCES [acc].[CostCenter] ([CompanyId], [Id]);
ALTER TABLE [acc].[JournalLine] WITH CHECK ADD CONSTRAINT [FK_acc_JournalLine__ProjectId] FOREIGN KEY ([CompanyId], [ProjectId]) REFERENCES [proj].[Project] ([CompanyId], [Id]);
ALTER TABLE [acc].[JournalLine] WITH CHECK ADD CONSTRAINT [FK_acc_JournalLine__CustomerId] FOREIGN KEY ([CompanyId], [CustomerId]) REFERENCES [par].[Customer] ([CompanyId], [Id]);
ALTER TABLE [acc].[JournalLine] WITH CHECK ADD CONSTRAINT [FK_acc_JournalLine__SupplierId] FOREIGN KEY ([CompanyId], [SupplierId]) REFERENCES [par].[Supplier] ([CompanyId], [Id]);
ALTER TABLE [acc].[JournalLine] WITH CHECK ADD CONSTRAINT [FK_acc_JournalLine__EmployeeId] FOREIGN KEY ([CompanyId], [EmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [acc].[PostingLog] WITH CHECK ADD CONSTRAINT [FK_acc_PostingLog__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [acc].[PostingLog] WITH CHECK ADD CONSTRAINT [FK_acc_PostingLog__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [acc].[AccountPeriodBalance] WITH CHECK ADD CONSTRAINT [FK_acc_AccountPeriodBalance__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [acc].[AccountPeriodBalance] WITH CHECK ADD CONSTRAINT [FK_acc_AccountPeriodBalance__FiscalPeriodId] FOREIGN KEY ([CompanyId], [FiscalPeriodId]) REFERENCES [acc].[FiscalPeriod] ([CompanyId], [Id]);
ALTER TABLE [acc].[AccountPeriodBalance] WITH CHECK ADD CONSTRAINT [FK_acc_AccountPeriodBalance__AccountId] FOREIGN KEY ([CompanyId], [AccountId]) REFERENCES [acc].[Account] ([CompanyId], [Id]);
ALTER TABLE [acc].[AccountPeriodBalance] WITH CHECK ADD CONSTRAINT [FK_acc_AccountPeriodBalance__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [cb].[CashBankAccount] WITH CHECK ADD CONSTRAINT [FK_cb_CashBankAccount__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cb].[CashBankAccount] WITH CHECK ADD CONSTRAINT [FK_cb_CashBankAccount__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [cb].[CashBankAccount] WITH CHECK ADD CONSTRAINT [FK_cb_CashBankAccount__LedgerAccountId] FOREIGN KEY ([CompanyId], [LedgerAccountId]) REFERENCES [acc].[Account] ([CompanyId], [Id]);
ALTER TABLE [cb].[CashBankAccount] WITH CHECK ADD CONSTRAINT [FK_cb_CashBankAccount__CurrencyId] FOREIGN KEY ([CurrencyId]) REFERENCES [core].[Currency] ([Id]);
ALTER TABLE [pay].[PaymentMethod] WITH CHECK ADD CONSTRAINT [FK_pay_PaymentMethod__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [pay].[PaymentMethod] WITH CHECK ADD CONSTRAINT [FK_pay_PaymentMethod__DefaultCashBankAccountId] FOREIGN KEY ([CompanyId], [DefaultCashBankAccountId]) REFERENCES [cb].[CashBankAccount] ([CompanyId], [Id]);
ALTER TABLE [cb].[FundTransfer] WITH CHECK ADD CONSTRAINT [FK_cb_FundTransfer__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cb].[FundTransfer] WITH CHECK ADD CONSTRAINT [FK_cb_FundTransfer__FromAccountId] FOREIGN KEY ([CompanyId], [FromAccountId]) REFERENCES [cb].[CashBankAccount] ([CompanyId], [Id]);
ALTER TABLE [cb].[FundTransfer] WITH CHECK ADD CONSTRAINT [FK_cb_FundTransfer__ToAccountId] FOREIGN KEY ([CompanyId], [ToAccountId]) REFERENCES [cb].[CashBankAccount] ([CompanyId], [Id]);
ALTER TABLE [cb].[FundTransfer] WITH CHECK ADD CONSTRAINT [FK_cb_FundTransfer__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [cb].[BankReconciliation] WITH CHECK ADD CONSTRAINT [FK_cb_BankReconciliation__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cb].[BankReconciliation] WITH CHECK ADD CONSTRAINT [FK_cb_BankReconciliation__CashBankAccountId] FOREIGN KEY ([CompanyId], [CashBankAccountId]) REFERENCES [cb].[CashBankAccount] ([CompanyId], [Id]);
ALTER TABLE [cb].[BankReconciliationItem] WITH CHECK ADD CONSTRAINT [FK_cb_BankReconciliationItem__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cb].[BankReconciliationItem] WITH CHECK ADD CONSTRAINT [FK_cb_BankReconciliationItem__ReconciliationId] FOREIGN KEY ([CompanyId], [ReconciliationId]) REFERENCES [cb].[BankReconciliation] ([CompanyId], [Id]);
ALTER TABLE [cb].[BankReconciliationItem] WITH CHECK ADD CONSTRAINT [FK_cb_BankReconciliationItem__JournalLineId] FOREIGN KEY ([CompanyId], [JournalLineId]) REFERENCES [acc].[JournalLine] ([CompanyId], [Id]);
ALTER TABLE [prc].[PriceList] WITH CHECK ADD CONSTRAINT [FK_prc_PriceList__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [prc].[PriceList] WITH CHECK ADD CONSTRAINT [FK_prc_PriceList__CurrencyId] FOREIGN KEY ([CurrencyId]) REFERENCES [core].[Currency] ([Id]);
ALTER TABLE [prc].[PriceList] WITH CHECK ADD CONSTRAINT [FK_prc_PriceList__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [prc].[PriceListItem] WITH CHECK ADD CONSTRAINT [FK_prc_PriceListItem__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [prc].[PriceListItem] WITH CHECK ADD CONSTRAINT [FK_prc_PriceListItem__PriceListId] FOREIGN KEY ([CompanyId], [PriceListId]) REFERENCES [prc].[PriceList] ([CompanyId], [Id]);
ALTER TABLE [prc].[PriceListItem] WITH CHECK ADD CONSTRAINT [FK_prc_PriceListItem__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [prc].[PriceListItem] WITH CHECK ADD CONSTRAINT [FK_prc_PriceListItem__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [prc].[DiscountRule] WITH CHECK ADD CONSTRAINT [FK_prc_DiscountRule__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [par].[CustomerGroup] WITH CHECK ADD CONSTRAINT [FK_par_CustomerGroup__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [par].[CustomerGroup] WITH CHECK ADD CONSTRAINT [FK_par_CustomerGroup__DefaultPriceListId] FOREIGN KEY ([CompanyId], [DefaultPriceListId]) REFERENCES [prc].[PriceList] ([CompanyId], [Id]);
ALTER TABLE [par].[SalesTerritory] WITH CHECK ADD CONSTRAINT [FK_par_SalesTerritory__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [par].[SalesTerritory] WITH CHECK ADD CONSTRAINT [FK_par_SalesTerritory__ParentId] FOREIGN KEY ([CompanyId], [ParentId]) REFERENCES [par].[SalesTerritory] ([CompanyId], [Id]);
ALTER TABLE [par].[Customer] WITH CHECK ADD CONSTRAINT [FK_par_Customer__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [par].[Customer] WITH CHECK ADD CONSTRAINT [FK_par_Customer__CustomerGroupId] FOREIGN KEY ([CompanyId], [CustomerGroupId]) REFERENCES [par].[CustomerGroup] ([CompanyId], [Id]);
ALTER TABLE [par].[Customer] WITH CHECK ADD CONSTRAINT [FK_par_Customer__DistrictId] FOREIGN KEY ([DistrictId]) REFERENCES [core].[GeoDistrict] ([Id]);
ALTER TABLE [par].[Customer] WITH CHECK ADD CONSTRAINT [FK_par_Customer__UpazilaId] FOREIGN KEY ([UpazilaId]) REFERENCES [core].[GeoUpazila] ([Id]);
ALTER TABLE [par].[Customer] WITH CHECK ADD CONSTRAINT [FK_par_Customer__PriceListId] FOREIGN KEY ([CompanyId], [PriceListId]) REFERENCES [prc].[PriceList] ([CompanyId], [Id]);
ALTER TABLE [par].[Customer] WITH CHECK ADD CONSTRAINT [FK_par_Customer__ReceivableAccountId] FOREIGN KEY ([CompanyId], [ReceivableAccountId]) REFERENCES [acc].[Account] ([CompanyId], [Id]);
ALTER TABLE [par].[Customer] WITH CHECK ADD CONSTRAINT [FK_par_Customer__SalesPersonEmployeeId] FOREIGN KEY ([CompanyId], [SalesPersonEmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [par].[Customer] WITH CHECK ADD CONSTRAINT [FK_par_Customer__TerritoryId] FOREIGN KEY ([CompanyId], [TerritoryId]) REFERENCES [par].[SalesTerritory] ([CompanyId], [Id]);
ALTER TABLE [par].[CustomerAddress] WITH CHECK ADD CONSTRAINT [FK_par_CustomerAddress__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [par].[CustomerAddress] WITH CHECK ADD CONSTRAINT [FK_par_CustomerAddress__CustomerId] FOREIGN KEY ([CompanyId], [CustomerId]) REFERENCES [par].[Customer] ([CompanyId], [Id]);
ALTER TABLE [par].[CustomerAddress] WITH CHECK ADD CONSTRAINT [FK_par_CustomerAddress__DistrictId] FOREIGN KEY ([DistrictId]) REFERENCES [core].[GeoDistrict] ([Id]);
ALTER TABLE [par].[CustomerAddress] WITH CHECK ADD CONSTRAINT [FK_par_CustomerAddress__UpazilaId] FOREIGN KEY ([UpazilaId]) REFERENCES [core].[GeoUpazila] ([Id]);
ALTER TABLE [par].[CustomerKyc] WITH CHECK ADD CONSTRAINT [FK_par_CustomerKyc__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [par].[CustomerKyc] WITH CHECK ADD CONSTRAINT [FK_par_CustomerKyc__CustomerId] FOREIGN KEY ([CompanyId], [CustomerId]) REFERENCES [par].[Customer] ([CompanyId], [Id]);
ALTER TABLE [par].[DealerProfile] WITH CHECK ADD CONSTRAINT [FK_par_DealerProfile__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [par].[DealerProfile] WITH CHECK ADD CONSTRAINT [FK_par_DealerProfile__CustomerId] FOREIGN KEY ([CompanyId], [CustomerId]) REFERENCES [par].[Customer] ([CompanyId], [Id]);
ALTER TABLE [par].[DealerProfile] WITH CHECK ADD CONSTRAINT [FK_par_DealerProfile__TerritoryId] FOREIGN KEY ([CompanyId], [TerritoryId]) REFERENCES [par].[SalesTerritory] ([CompanyId], [Id]);
ALTER TABLE [par].[Supplier] WITH CHECK ADD CONSTRAINT [FK_par_Supplier__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [par].[Supplier] WITH CHECK ADD CONSTRAINT [FK_par_Supplier__DistrictId] FOREIGN KEY ([DistrictId]) REFERENCES [core].[GeoDistrict] ([Id]);
ALTER TABLE [par].[Supplier] WITH CHECK ADD CONSTRAINT [FK_par_Supplier__PayableAccountId] FOREIGN KEY ([CompanyId], [PayableAccountId]) REFERENCES [acc].[Account] ([CompanyId], [Id]);
ALTER TABLE [par].[SupplierProduct] WITH CHECK ADD CONSTRAINT [FK_par_SupplierProduct__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [par].[SupplierProduct] WITH CHECK ADD CONSTRAINT [FK_par_SupplierProduct__SupplierId] FOREIGN KEY ([CompanyId], [SupplierId]) REFERENCES [par].[Supplier] ([CompanyId], [Id]);
ALTER TABLE [par].[SupplierProduct] WITH CHECK ADD CONSTRAINT [FK_par_SupplierProduct__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [hr].[Department] WITH CHECK ADD CONSTRAINT [FK_hr_Department__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [hr].[Department] WITH CHECK ADD CONSTRAINT [FK_hr_Department__ParentId] FOREIGN KEY ([CompanyId], [ParentId]) REFERENCES [hr].[Department] ([CompanyId], [Id]);
ALTER TABLE [hr].[Designation] WITH CHECK ADD CONSTRAINT [FK_hr_Designation__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [hr].[Employee] WITH CHECK ADD CONSTRAINT [FK_hr_Employee__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [hr].[Employee] WITH CHECK ADD CONSTRAINT [FK_hr_Employee__DepartmentId] FOREIGN KEY ([CompanyId], [DepartmentId]) REFERENCES [hr].[Department] ([CompanyId], [Id]);
ALTER TABLE [hr].[Employee] WITH CHECK ADD CONSTRAINT [FK_hr_Employee__DesignationId] FOREIGN KEY ([CompanyId], [DesignationId]) REFERENCES [hr].[Designation] ([CompanyId], [Id]);
ALTER TABLE [hr].[Employee] WITH CHECK ADD CONSTRAINT [FK_hr_Employee__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [hr].[Employee] WITH CHECK ADD CONSTRAINT [FK_hr_Employee__FactoryId] FOREIGN KEY ([CompanyId], [FactoryId]) REFERENCES [org].[Factory] ([CompanyId], [Id]);
ALTER TABLE [hr].[Employee] WITH CHECK ADD CONSTRAINT [FK_hr_Employee__UserId] FOREIGN KEY ([UserId]) REFERENCES [sec].[User] ([Id]);
ALTER TABLE [hr].[SalaryComponent] WITH CHECK ADD CONSTRAINT [FK_hr_SalaryComponent__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [hr].[SalaryComponent] WITH CHECK ADD CONSTRAINT [FK_hr_SalaryComponent__ExpenseAccountId] FOREIGN KEY ([CompanyId], [ExpenseAccountId]) REFERENCES [acc].[Account] ([CompanyId], [Id]);
ALTER TABLE [hr].[EmployeeSalaryComponent] WITH CHECK ADD CONSTRAINT [FK_hr_EmployeeSalaryComponent__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [hr].[EmployeeSalaryComponent] WITH CHECK ADD CONSTRAINT [FK_hr_EmployeeSalaryComponent__EmployeeId] FOREIGN KEY ([CompanyId], [EmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [hr].[EmployeeSalaryComponent] WITH CHECK ADD CONSTRAINT [FK_hr_EmployeeSalaryComponent__SalaryComponentId] FOREIGN KEY ([CompanyId], [SalaryComponentId]) REFERENCES [hr].[SalaryComponent] ([CompanyId], [Id]);
ALTER TABLE [hr].[Attendance] WITH CHECK ADD CONSTRAINT [FK_hr_Attendance__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [hr].[Attendance] WITH CHECK ADD CONSTRAINT [FK_hr_Attendance__EmployeeId] FOREIGN KEY ([CompanyId], [EmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [hr].[LeaveType] WITH CHECK ADD CONSTRAINT [FK_hr_LeaveType__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [hr].[LeaveApplication] WITH CHECK ADD CONSTRAINT [FK_hr_LeaveApplication__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [hr].[LeaveApplication] WITH CHECK ADD CONSTRAINT [FK_hr_LeaveApplication__EmployeeId] FOREIGN KEY ([CompanyId], [EmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [hr].[LeaveApplication] WITH CHECK ADD CONSTRAINT [FK_hr_LeaveApplication__LeaveTypeId] FOREIGN KEY ([CompanyId], [LeaveTypeId]) REFERENCES [hr].[LeaveType] ([CompanyId], [Id]);
ALTER TABLE [hr].[EmployeeAdvance] WITH CHECK ADD CONSTRAINT [FK_hr_EmployeeAdvance__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [hr].[EmployeeAdvance] WITH CHECK ADD CONSTRAINT [FK_hr_EmployeeAdvance__EmployeeId] FOREIGN KEY ([CompanyId], [EmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [hr].[EmployeeAdvance] WITH CHECK ADD CONSTRAINT [FK_hr_EmployeeAdvance__CashBankAccountId] FOREIGN KEY ([CompanyId], [CashBankAccountId]) REFERENCES [cb].[CashBankAccount] ([CompanyId], [Id]);
ALTER TABLE [hr].[EmployeeAdvance] WITH CHECK ADD CONSTRAINT [FK_hr_EmployeeAdvance__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [hr].[PayrollRun] WITH CHECK ADD CONSTRAINT [FK_hr_PayrollRun__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [hr].[PayrollRun] WITH CHECK ADD CONSTRAINT [FK_hr_PayrollRun__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [hr].[PayrollRun] WITH CHECK ADD CONSTRAINT [FK_hr_PayrollRun__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [hr].[PayrollLine] WITH CHECK ADD CONSTRAINT [FK_hr_PayrollLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [hr].[PayrollLine] WITH CHECK ADD CONSTRAINT [FK_hr_PayrollLine__PayrollRunId] FOREIGN KEY ([CompanyId], [PayrollRunId]) REFERENCES [hr].[PayrollRun] ([CompanyId], [Id]);
ALTER TABLE [hr].[PayrollLine] WITH CHECK ADD CONSTRAINT [FK_hr_PayrollLine__EmployeeId] FOREIGN KEY ([CompanyId], [EmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [hr].[PayrollLine] WITH CHECK ADD CONSTRAINT [FK_hr_PayrollLine__PaymentMethodId] FOREIGN KEY ([CompanyId], [PaymentMethodId]) REFERENCES [pay].[PaymentMethod] ([CompanyId], [Id]);
ALTER TABLE [hr].[PayrollLineComponent] WITH CHECK ADD CONSTRAINT [FK_hr_PayrollLineComponent__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [hr].[PayrollLineComponent] WITH CHECK ADD CONSTRAINT [FK_hr_PayrollLineComponent__PayrollLineId] FOREIGN KEY ([CompanyId], [PayrollLineId]) REFERENCES [hr].[PayrollLine] ([CompanyId], [Id]);
ALTER TABLE [hr].[PayrollLineComponent] WITH CHECK ADD CONSTRAINT [FK_hr_PayrollLineComponent__SalaryComponentId] FOREIGN KEY ([CompanyId], [SalaryComponentId]) REFERENCES [hr].[SalaryComponent] ([CompanyId], [Id]);
ALTER TABLE [inv].[Batch] WITH CHECK ADD CONSTRAINT [FK_inv_Batch__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [inv].[Batch] WITH CHECK ADD CONSTRAINT [FK_inv_Batch__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [inv].[Batch] WITH CHECK ADD CONSTRAINT [FK_inv_Batch__SupplierId] FOREIGN KEY ([CompanyId], [SupplierId]) REFERENCES [par].[Supplier] ([CompanyId], [Id]);
ALTER TABLE [inv].[SerialNumber] WITH CHECK ADD CONSTRAINT [FK_inv_SerialNumber__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [inv].[SerialNumber] WITH CHECK ADD CONSTRAINT [FK_inv_SerialNumber__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [inv].[SerialNumber] WITH CHECK ADD CONSTRAINT [FK_inv_SerialNumber__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [inv].[SerialNumber] WITH CHECK ADD CONSTRAINT [FK_inv_SerialNumber__CurrentWarehouseId] FOREIGN KEY ([CompanyId], [CurrentWarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockLedger] WITH CHECK ADD CONSTRAINT [FK_inv_StockLedger__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [inv].[StockLedger] WITH CHECK ADD CONSTRAINT [FK_inv_StockLedger__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockLedger] WITH CHECK ADD CONSTRAINT [FK_inv_StockLedger__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockLedger] WITH CHECK ADD CONSTRAINT [FK_inv_StockLedger__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockLedger] WITH CHECK ADD CONSTRAINT [FK_inv_StockLedger__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockLedger] WITH CHECK ADD CONSTRAINT [FK_inv_StockLedger__SerialId] FOREIGN KEY ([CompanyId], [SerialId]) REFERENCES [inv].[SerialNumber] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockLedger] WITH CHECK ADD CONSTRAINT [FK_inv_StockLedger__EntryUnitId] FOREIGN KEY ([CompanyId], [EntryUnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockLedger] WITH CHECK ADD CONSTRAINT [FK_inv_StockLedger__ReversalOfLedgerId] FOREIGN KEY ([CompanyId], [ReversalOfLedgerId]) REFERENCES [inv].[StockLedger] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockBalance] WITH CHECK ADD CONSTRAINT [FK_inv_StockBalance__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [inv].[StockBalance] WITH CHECK ADD CONSTRAINT [FK_inv_StockBalance__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockBalance] WITH CHECK ADD CONSTRAINT [FK_inv_StockBalance__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockBalance] WITH CHECK ADD CONSTRAINT [FK_inv_StockBalance__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockBalance] WITH CHECK ADD CONSTRAINT [FK_inv_StockBalance__LastLedgerId] FOREIGN KEY ([CompanyId], [LastLedgerId]) REFERENCES [inv].[StockLedger] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockValuationLayer] WITH CHECK ADD CONSTRAINT [FK_inv_StockValuationLayer__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [inv].[StockValuationLayer] WITH CHECK ADD CONSTRAINT [FK_inv_StockValuationLayer__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockValuationLayer] WITH CHECK ADD CONSTRAINT [FK_inv_StockValuationLayer__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockValuationLayer] WITH CHECK ADD CONSTRAINT [FK_inv_StockValuationLayer__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockValuationLayer] WITH CHECK ADD CONSTRAINT [FK_inv_StockValuationLayer__SourceLedgerId] FOREIGN KEY ([CompanyId], [SourceLedgerId]) REFERENCES [inv].[StockLedger] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockReservation] WITH CHECK ADD CONSTRAINT [FK_inv_StockReservation__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [inv].[StockReservation] WITH CHECK ADD CONSTRAINT [FK_inv_StockReservation__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockReservation] WITH CHECK ADD CONSTRAINT [FK_inv_StockReservation__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockReservation] WITH CHECK ADD CONSTRAINT [FK_inv_StockReservation__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [inv].[ReorderRule] WITH CHECK ADD CONSTRAINT [FK_inv_ReorderRule__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [inv].[ReorderRule] WITH CHECK ADD CONSTRAINT [FK_inv_ReorderRule__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [inv].[ReorderRule] WITH CHECK ADD CONSTRAINT [FK_inv_ReorderRule__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockTransfer] WITH CHECK ADD CONSTRAINT [FK_inv_StockTransfer__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [inv].[StockTransfer] WITH CHECK ADD CONSTRAINT [FK_inv_StockTransfer__FromWarehouseId] FOREIGN KEY ([CompanyId], [FromWarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockTransfer] WITH CHECK ADD CONSTRAINT [FK_inv_StockTransfer__ToWarehouseId] FOREIGN KEY ([CompanyId], [ToWarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockTransferLine] WITH CHECK ADD CONSTRAINT [FK_inv_StockTransferLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [inv].[StockTransferLine] WITH CHECK ADD CONSTRAINT [FK_inv_StockTransferLine__TransferId] FOREIGN KEY ([CompanyId], [TransferId]) REFERENCES [inv].[StockTransfer] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockTransferLine] WITH CHECK ADD CONSTRAINT [FK_inv_StockTransferLine__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockTransferLine] WITH CHECK ADD CONSTRAINT [FK_inv_StockTransferLine__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockTransferLine] WITH CHECK ADD CONSTRAINT [FK_inv_StockTransferLine__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockAdjustment] WITH CHECK ADD CONSTRAINT [FK_inv_StockAdjustment__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [inv].[StockAdjustment] WITH CHECK ADD CONSTRAINT [FK_inv_StockAdjustment__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockAdjustment] WITH CHECK ADD CONSTRAINT [FK_inv_StockAdjustment__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockAdjustmentLine] WITH CHECK ADD CONSTRAINT [FK_inv_StockAdjustmentLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [inv].[StockAdjustmentLine] WITH CHECK ADD CONSTRAINT [FK_inv_StockAdjustmentLine__AdjustmentId] FOREIGN KEY ([CompanyId], [AdjustmentId]) REFERENCES [inv].[StockAdjustment] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockAdjustmentLine] WITH CHECK ADD CONSTRAINT [FK_inv_StockAdjustmentLine__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockAdjustmentLine] WITH CHECK ADD CONSTRAINT [FK_inv_StockAdjustmentLine__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [inv].[LineSerial] WITH CHECK ADD CONSTRAINT [FK_inv_LineSerial__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [inv].[LineSerial] WITH CHECK ADD CONSTRAINT [FK_inv_LineSerial__SerialId] FOREIGN KEY ([CompanyId], [SerialId]) REFERENCES [inv].[SerialNumber] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockPeriodSnapshot] WITH CHECK ADD CONSTRAINT [FK_inv_StockPeriodSnapshot__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [inv].[StockPeriodSnapshot] WITH CHECK ADD CONSTRAINT [FK_inv_StockPeriodSnapshot__FiscalPeriodId] FOREIGN KEY ([CompanyId], [FiscalPeriodId]) REFERENCES [acc].[FiscalPeriod] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockPeriodSnapshot] WITH CHECK ADD CONSTRAINT [FK_inv_StockPeriodSnapshot__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [inv].[StockPeriodSnapshot] WITH CHECK ADD CONSTRAINT [FK_inv_StockPeriodSnapshot__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [proj].[Project] WITH CHECK ADD CONSTRAINT [FK_proj_Project__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [proj].[Project] WITH CHECK ADD CONSTRAINT [FK_proj_Project__CustomerId] FOREIGN KEY ([CompanyId], [CustomerId]) REFERENCES [par].[Customer] ([CompanyId], [Id]);
ALTER TABLE [proj].[Project] WITH CHECK ADD CONSTRAINT [FK_proj_Project__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [proj].[Project] WITH CHECK ADD CONSTRAINT [FK_proj_Project__ProjectManagerEmployeeId] FOREIGN KEY ([CompanyId], [ProjectManagerEmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [proj].[ProjectMilestone] WITH CHECK ADD CONSTRAINT [FK_proj_ProjectMilestone__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [proj].[ProjectMilestone] WITH CHECK ADD CONSTRAINT [FK_proj_ProjectMilestone__ProjectId] FOREIGN KEY ([CompanyId], [ProjectId]) REFERENCES [proj].[Project] ([CompanyId], [Id]);
ALTER TABLE [proj].[ProjectMilestone] WITH CHECK ADD CONSTRAINT [FK_proj_ProjectMilestone__SalesInvoiceId] FOREIGN KEY ([CompanyId], [SalesInvoiceId]) REFERENCES [sal].[SalesInvoice] ([CompanyId], [Id]);
ALTER TABLE [cus].[CustomOrder] WITH CHECK ADD CONSTRAINT [FK_cus_CustomOrder__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cus].[CustomOrder] WITH CHECK ADD CONSTRAINT [FK_cus_CustomOrder__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [cus].[CustomOrder] WITH CHECK ADD CONSTRAINT [FK_cus_CustomOrder__CustomerId] FOREIGN KEY ([CompanyId], [CustomerId]) REFERENCES [par].[Customer] ([CompanyId], [Id]);
ALTER TABLE [cus].[CustomOrder] WITH CHECK ADD CONSTRAINT [FK_cus_CustomOrder__ProjectId] FOREIGN KEY ([CompanyId], [ProjectId]) REFERENCES [proj].[Project] ([CompanyId], [Id]);
ALTER TABLE [cus].[CustomOrder] WITH CHECK ADD CONSTRAINT [FK_cus_CustomOrder__QuotationId] FOREIGN KEY ([CompanyId], [QuotationId]) REFERENCES [sal].[Quotation] ([CompanyId], [Id]);
ALTER TABLE [cus].[CustomOrder] WITH CHECK ADD CONSTRAINT [FK_cus_CustomOrder__DesignerEmployeeId] FOREIGN KEY ([CompanyId], [DesignerEmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [cus].[CustomOrder] WITH CHECK ADD CONSTRAINT [FK_cus_CustomOrder__SalesPersonEmployeeId] FOREIGN KEY ([CompanyId], [SalesPersonEmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [cus].[CustomOrderItem] WITH CHECK ADD CONSTRAINT [FK_cus_CustomOrderItem__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cus].[CustomOrderItem] WITH CHECK ADD CONSTRAINT [FK_cus_CustomOrderItem__CustomOrderId] FOREIGN KEY ([CompanyId], [CustomOrderId]) REFERENCES [cus].[CustomOrder] ([CompanyId], [Id]);
ALTER TABLE [cus].[CustomOrderItem] WITH CHECK ADD CONSTRAINT [FK_cus_CustomOrderItem__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [cus].[CustomOrderItem] WITH CHECK ADD CONSTRAINT [FK_cus_CustomOrderItem__BomId] FOREIGN KEY ([CompanyId], [BomId]) REFERENCES [mfg].[Bom] ([CompanyId], [Id]);
ALTER TABLE [cus].[CustomOrderItem] WITH CHECK ADD CONSTRAINT [FK_cus_CustomOrderItem__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [cus].[CustomOrderStatusHistory] WITH CHECK ADD CONSTRAINT [FK_cus_CustomOrderStatusHistory__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [cus].[CustomOrderStatusHistory] WITH CHECK ADD CONSTRAINT [FK_cus_CustomOrderStatusHistory__CustomOrderId] FOREIGN KEY ([CompanyId], [CustomOrderId]) REFERENCES [cus].[CustomOrder] ([CompanyId], [Id]);
ALTER TABLE [pos].[Counter] WITH CHECK ADD CONSTRAINT [FK_pos_Counter__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [pos].[Counter] WITH CHECK ADD CONSTRAINT [FK_pos_Counter__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [pos].[Counter] WITH CHECK ADD CONSTRAINT [FK_pos_Counter__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [pos].[Counter] WITH CHECK ADD CONSTRAINT [FK_pos_Counter__DefaultCashBankAccountId] FOREIGN KEY ([CompanyId], [DefaultCashBankAccountId]) REFERENCES [cb].[CashBankAccount] ([CompanyId], [Id]);
ALTER TABLE [pos].[CashRegisterSession] WITH CHECK ADD CONSTRAINT [FK_pos_CashRegisterSession__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [pos].[CashRegisterSession] WITH CHECK ADD CONSTRAINT [FK_pos_CashRegisterSession__CounterId] FOREIGN KEY ([CompanyId], [CounterId]) REFERENCES [pos].[Counter] ([CompanyId], [Id]);
ALTER TABLE [pos].[CashMovement] WITH CHECK ADD CONSTRAINT [FK_pos_CashMovement__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [pos].[CashMovement] WITH CHECK ADD CONSTRAINT [FK_pos_CashMovement__SessionId] FOREIGN KEY ([CompanyId], [SessionId]) REFERENCES [pos].[CashRegisterSession] ([CompanyId], [Id]);
ALTER TABLE [pos].[CashMovement] WITH CHECK ADD CONSTRAINT [FK_pos_CashMovement__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [sal].[Quotation] WITH CHECK ADD CONSTRAINT [FK_sal_Quotation__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sal].[Quotation] WITH CHECK ADD CONSTRAINT [FK_sal_Quotation__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [sal].[Quotation] WITH CHECK ADD CONSTRAINT [FK_sal_Quotation__CustomerId] FOREIGN KEY ([CompanyId], [CustomerId]) REFERENCES [par].[Customer] ([CompanyId], [Id]);
ALTER TABLE [sal].[Quotation] WITH CHECK ADD CONSTRAINT [FK_sal_Quotation__PriceListId] FOREIGN KEY ([CompanyId], [PriceListId]) REFERENCES [prc].[PriceList] ([CompanyId], [Id]);
ALTER TABLE [sal].[Quotation] WITH CHECK ADD CONSTRAINT [FK_sal_Quotation__SalesPersonEmployeeId] FOREIGN KEY ([CompanyId], [SalesPersonEmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [sal].[Quotation] WITH CHECK ADD CONSTRAINT [FK_sal_Quotation__ProjectId] FOREIGN KEY ([CompanyId], [ProjectId]) REFERENCES [proj].[Project] ([CompanyId], [Id]);
ALTER TABLE [sal].[QuotationLine] WITH CHECK ADD CONSTRAINT [FK_sal_QuotationLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sal].[QuotationLine] WITH CHECK ADD CONSTRAINT [FK_sal_QuotationLine__QuotationId] FOREIGN KEY ([CompanyId], [QuotationId]) REFERENCES [sal].[Quotation] ([CompanyId], [Id]);
ALTER TABLE [sal].[QuotationLine] WITH CHECK ADD CONSTRAINT [FK_sal_QuotationLine__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [sal].[QuotationLine] WITH CHECK ADD CONSTRAINT [FK_sal_QuotationLine__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [sal].[QuotationLine] WITH CHECK ADD CONSTRAINT [FK_sal_QuotationLine__TaxRateId] FOREIGN KEY ([CompanyId], [TaxRateId]) REFERENCES [cat].[TaxRate] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesOrder] WITH CHECK ADD CONSTRAINT [FK_sal_SalesOrder__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sal].[SalesOrder] WITH CHECK ADD CONSTRAINT [FK_sal_SalesOrder__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesOrder] WITH CHECK ADD CONSTRAINT [FK_sal_SalesOrder__CustomerId] FOREIGN KEY ([CompanyId], [CustomerId]) REFERENCES [par].[Customer] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesOrder] WITH CHECK ADD CONSTRAINT [FK_sal_SalesOrder__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesOrder] WITH CHECK ADD CONSTRAINT [FK_sal_SalesOrder__QuotationId] FOREIGN KEY ([CompanyId], [QuotationId]) REFERENCES [sal].[Quotation] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesOrder] WITH CHECK ADD CONSTRAINT [FK_sal_SalesOrder__CustomOrderId] FOREIGN KEY ([CompanyId], [CustomOrderId]) REFERENCES [cus].[CustomOrder] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesOrder] WITH CHECK ADD CONSTRAINT [FK_sal_SalesOrder__ProjectId] FOREIGN KEY ([CompanyId], [ProjectId]) REFERENCES [proj].[Project] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesOrder] WITH CHECK ADD CONSTRAINT [FK_sal_SalesOrder__SalesPersonEmployeeId] FOREIGN KEY ([CompanyId], [SalesPersonEmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesOrder] WITH CHECK ADD CONSTRAINT [FK_sal_SalesOrder__DeliveryAddressId] FOREIGN KEY ([CompanyId], [DeliveryAddressId]) REFERENCES [par].[CustomerAddress] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesOrderLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesOrderLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sal].[SalesOrderLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesOrderLine__SalesOrderId] FOREIGN KEY ([CompanyId], [SalesOrderId]) REFERENCES [sal].[SalesOrder] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesOrderLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesOrderLine__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesOrderLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesOrderLine__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesOrderLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesOrderLine__TaxRateId] FOREIGN KEY ([CompanyId], [TaxRateId]) REFERENCES [cat].[TaxRate] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesInvoice] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoice__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sal].[SalesInvoice] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoice__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesInvoice] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoice__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesInvoice] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoice__CustomerId] FOREIGN KEY ([CompanyId], [CustomerId]) REFERENCES [par].[Customer] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesInvoice] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoice__SalesOrderId] FOREIGN KEY ([CompanyId], [SalesOrderId]) REFERENCES [sal].[SalesOrder] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesInvoice] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoice__ProjectId] FOREIGN KEY ([CompanyId], [ProjectId]) REFERENCES [proj].[Project] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesInvoice] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoice__PosSessionId] FOREIGN KEY ([CompanyId], [PosSessionId]) REFERENCES [pos].[CashRegisterSession] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesInvoice] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoice__SalesPersonEmployeeId] FOREIGN KEY ([CompanyId], [SalesPersonEmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesInvoice] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoice__CurrencyId] FOREIGN KEY ([CurrencyId]) REFERENCES [core].[Currency] ([Id]);
ALTER TABLE [sal].[SalesInvoice] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoice__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesInvoiceLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoiceLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sal].[SalesInvoiceLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoiceLine__SalesInvoiceId] FOREIGN KEY ([CompanyId], [SalesInvoiceId]) REFERENCES [sal].[SalesInvoice] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesInvoiceLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoiceLine__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesInvoiceLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoiceLine__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesInvoiceLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoiceLine__TaxRateId] FOREIGN KEY ([CompanyId], [TaxRateId]) REFERENCES [cat].[TaxRate] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesInvoiceLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoiceLine__SalesOrderLineId] FOREIGN KEY ([CompanyId], [SalesOrderLineId]) REFERENCES [sal].[SalesOrderLine] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesInvoiceLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesInvoiceLine__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesReturn] WITH CHECK ADD CONSTRAINT [FK_sal_SalesReturn__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sal].[SalesReturn] WITH CHECK ADD CONSTRAINT [FK_sal_SalesReturn__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesReturn] WITH CHECK ADD CONSTRAINT [FK_sal_SalesReturn__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesReturn] WITH CHECK ADD CONSTRAINT [FK_sal_SalesReturn__CustomerId] FOREIGN KEY ([CompanyId], [CustomerId]) REFERENCES [par].[Customer] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesReturn] WITH CHECK ADD CONSTRAINT [FK_sal_SalesReturn__SalesInvoiceId] FOREIGN KEY ([CompanyId], [SalesInvoiceId]) REFERENCES [sal].[SalesInvoice] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesReturn] WITH CHECK ADD CONSTRAINT [FK_sal_SalesReturn__RefundPaymentMethodId] FOREIGN KEY ([CompanyId], [RefundPaymentMethodId]) REFERENCES [pay].[PaymentMethod] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesReturn] WITH CHECK ADD CONSTRAINT [FK_sal_SalesReturn__RefundCashBankAccountId] FOREIGN KEY ([CompanyId], [RefundCashBankAccountId]) REFERENCES [cb].[CashBankAccount] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesReturn] WITH CHECK ADD CONSTRAINT [FK_sal_SalesReturn__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesReturnLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesReturnLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sal].[SalesReturnLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesReturnLine__SalesReturnId] FOREIGN KEY ([CompanyId], [SalesReturnId]) REFERENCES [sal].[SalesReturn] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesReturnLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesReturnLine__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesReturnLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesReturnLine__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesReturnLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesReturnLine__TaxRateId] FOREIGN KEY ([CompanyId], [TaxRateId]) REFERENCES [cat].[TaxRate] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesReturnLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesReturnLine__SalesInvoiceLineId] FOREIGN KEY ([CompanyId], [SalesInvoiceLineId]) REFERENCES [sal].[SalesInvoiceLine] ([CompanyId], [Id]);
ALTER TABLE [sal].[SalesReturnLine] WITH CHECK ADD CONSTRAINT [FK_sal_SalesReturnLine__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [sal].[Vehicle] WITH CHECK ADD CONSTRAINT [FK_sal_Vehicle__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sal].[DeliveryOrder] WITH CHECK ADD CONSTRAINT [FK_sal_DeliveryOrder__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sal].[DeliveryOrder] WITH CHECK ADD CONSTRAINT [FK_sal_DeliveryOrder__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [sal].[DeliveryOrder] WITH CHECK ADD CONSTRAINT [FK_sal_DeliveryOrder__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [sal].[DeliveryOrder] WITH CHECK ADD CONSTRAINT [FK_sal_DeliveryOrder__SalesOrderId] FOREIGN KEY ([CompanyId], [SalesOrderId]) REFERENCES [sal].[SalesOrder] ([CompanyId], [Id]);
ALTER TABLE [sal].[DeliveryOrder] WITH CHECK ADD CONSTRAINT [FK_sal_DeliveryOrder__SalesInvoiceId] FOREIGN KEY ([CompanyId], [SalesInvoiceId]) REFERENCES [sal].[SalesInvoice] ([CompanyId], [Id]);
ALTER TABLE [sal].[DeliveryOrder] WITH CHECK ADD CONSTRAINT [FK_sal_DeliveryOrder__CustomerId] FOREIGN KEY ([CompanyId], [CustomerId]) REFERENCES [par].[Customer] ([CompanyId], [Id]);
ALTER TABLE [sal].[DeliveryOrder] WITH CHECK ADD CONSTRAINT [FK_sal_DeliveryOrder__DeliveryAddressId] FOREIGN KEY ([CompanyId], [DeliveryAddressId]) REFERENCES [par].[CustomerAddress] ([CompanyId], [Id]);
ALTER TABLE [sal].[DeliveryOrder] WITH CHECK ADD CONSTRAINT [FK_sal_DeliveryOrder__VehicleId] FOREIGN KEY ([CompanyId], [VehicleId]) REFERENCES [sal].[Vehicle] ([CompanyId], [Id]);
ALTER TABLE [sal].[DeliveryOrder] WITH CHECK ADD CONSTRAINT [FK_sal_DeliveryOrder__DriverEmployeeId] FOREIGN KEY ([CompanyId], [DriverEmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [sal].[DeliveryOrderLine] WITH CHECK ADD CONSTRAINT [FK_sal_DeliveryOrderLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sal].[DeliveryOrderLine] WITH CHECK ADD CONSTRAINT [FK_sal_DeliveryOrderLine__DeliveryOrderId] FOREIGN KEY ([CompanyId], [DeliveryOrderId]) REFERENCES [sal].[DeliveryOrder] ([CompanyId], [Id]);
ALTER TABLE [sal].[DeliveryOrderLine] WITH CHECK ADD CONSTRAINT [FK_sal_DeliveryOrderLine__SalesOrderLineId] FOREIGN KEY ([CompanyId], [SalesOrderLineId]) REFERENCES [sal].[SalesOrderLine] ([CompanyId], [Id]);
ALTER TABLE [sal].[DeliveryOrderLine] WITH CHECK ADD CONSTRAINT [FK_sal_DeliveryOrderLine__SalesInvoiceLineId] FOREIGN KEY ([CompanyId], [SalesInvoiceLineId]) REFERENCES [sal].[SalesInvoiceLine] ([CompanyId], [Id]);
ALTER TABLE [sal].[DeliveryOrderLine] WITH CHECK ADD CONSTRAINT [FK_sal_DeliveryOrderLine__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [sal].[DeliveryOrderLine] WITH CHECK ADD CONSTRAINT [FK_sal_DeliveryOrderLine__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [sal].[DeliveryOrderLine] WITH CHECK ADD CONSTRAINT [FK_sal_DeliveryOrderLine__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [sal].[CommissionRule] WITH CHECK ADD CONSTRAINT [FK_sal_CommissionRule__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sal].[CommissionRule] WITH CHECK ADD CONSTRAINT [FK_sal_CommissionRule__CategoryId] FOREIGN KEY ([CompanyId], [CategoryId]) REFERENCES [cat].[Category] ([CompanyId], [Id]);
ALTER TABLE [sal].[CommissionRule] WITH CHECK ADD CONSTRAINT [FK_sal_CommissionRule__EmployeeId] FOREIGN KEY ([CompanyId], [EmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [sal].[CommissionRule] WITH CHECK ADD CONSTRAINT [FK_sal_CommissionRule__CustomerId] FOREIGN KEY ([CompanyId], [CustomerId]) REFERENCES [par].[Customer] ([CompanyId], [Id]);
ALTER TABLE [sal].[CommissionEntry] WITH CHECK ADD CONSTRAINT [FK_sal_CommissionEntry__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sal].[CommissionEntry] WITH CHECK ADD CONSTRAINT [FK_sal_CommissionEntry__SalesInvoiceId] FOREIGN KEY ([CompanyId], [SalesInvoiceId]) REFERENCES [sal].[SalesInvoice] ([CompanyId], [Id]);
ALTER TABLE [sal].[CommissionEntry] WITH CHECK ADD CONSTRAINT [FK_sal_CommissionEntry__RuleId] FOREIGN KEY ([CompanyId], [RuleId]) REFERENCES [sal].[CommissionRule] ([CompanyId], [Id]);
ALTER TABLE [sal].[CommissionEntry] WITH CHECK ADD CONSTRAINT [FK_sal_CommissionEntry__EmployeeId] FOREIGN KEY ([CompanyId], [EmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [sal].[CommissionEntry] WITH CHECK ADD CONSTRAINT [FK_sal_CommissionEntry__CustomerId] FOREIGN KEY ([CompanyId], [CustomerId]) REFERENCES [par].[Customer] ([CompanyId], [Id]);
ALTER TABLE [sal].[CommissionEntry] WITH CHECK ADD CONSTRAINT [FK_sal_CommissionEntry__PayrollLineId] FOREIGN KEY ([CompanyId], [PayrollLineId]) REFERENCES [hr].[PayrollLine] ([CompanyId], [Id]);
ALTER TABLE [sal].[CommissionEntry] WITH CHECK ADD CONSTRAINT [FK_sal_CommissionEntry__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [pay].[CustomerReceipt] WITH CHECK ADD CONSTRAINT [FK_pay_CustomerReceipt__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [pay].[CustomerReceipt] WITH CHECK ADD CONSTRAINT [FK_pay_CustomerReceipt__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [pay].[CustomerReceipt] WITH CHECK ADD CONSTRAINT [FK_pay_CustomerReceipt__CustomerId] FOREIGN KEY ([CompanyId], [CustomerId]) REFERENCES [par].[Customer] ([CompanyId], [Id]);
ALTER TABLE [pay].[CustomerReceipt] WITH CHECK ADD CONSTRAINT [FK_pay_CustomerReceipt__PaymentMethodId] FOREIGN KEY ([CompanyId], [PaymentMethodId]) REFERENCES [pay].[PaymentMethod] ([CompanyId], [Id]);
ALTER TABLE [pay].[CustomerReceipt] WITH CHECK ADD CONSTRAINT [FK_pay_CustomerReceipt__CashBankAccountId] FOREIGN KEY ([CompanyId], [CashBankAccountId]) REFERENCES [cb].[CashBankAccount] ([CompanyId], [Id]);
ALTER TABLE [pay].[CustomerReceipt] WITH CHECK ADD CONSTRAINT [FK_pay_CustomerReceipt__PosSessionId] FOREIGN KEY ([CompanyId], [PosSessionId]) REFERENCES [pos].[CashRegisterSession] ([CompanyId], [Id]);
ALTER TABLE [pay].[CustomerReceipt] WITH CHECK ADD CONSTRAINT [FK_pay_CustomerReceipt__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [pay].[CustomerReceiptAllocation] WITH CHECK ADD CONSTRAINT [FK_pay_CustomerReceiptAllocation__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [pay].[CustomerReceiptAllocation] WITH CHECK ADD CONSTRAINT [FK_pay_CustomerReceiptAllocation__ReceiptId] FOREIGN KEY ([CompanyId], [ReceiptId]) REFERENCES [pay].[CustomerReceipt] ([CompanyId], [Id]);
ALTER TABLE [pay].[CustomerReceiptAllocation] WITH CHECK ADD CONSTRAINT [FK_pay_CustomerReceiptAllocation__SalesInvoiceId] FOREIGN KEY ([CompanyId], [SalesInvoiceId]) REFERENCES [sal].[SalesInvoice] ([CompanyId], [Id]);
ALTER TABLE [pay].[CustomerReceiptAllocation] WITH CHECK ADD CONSTRAINT [FK_pay_CustomerReceiptAllocation__SalesOrderId] FOREIGN KEY ([CompanyId], [SalesOrderId]) REFERENCES [sal].[SalesOrder] ([CompanyId], [Id]);
ALTER TABLE [pay].[SupplierPayment] WITH CHECK ADD CONSTRAINT [FK_pay_SupplierPayment__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [pay].[SupplierPayment] WITH CHECK ADD CONSTRAINT [FK_pay_SupplierPayment__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [pay].[SupplierPayment] WITH CHECK ADD CONSTRAINT [FK_pay_SupplierPayment__SupplierId] FOREIGN KEY ([CompanyId], [SupplierId]) REFERENCES [par].[Supplier] ([CompanyId], [Id]);
ALTER TABLE [pay].[SupplierPayment] WITH CHECK ADD CONSTRAINT [FK_pay_SupplierPayment__PaymentMethodId] FOREIGN KEY ([CompanyId], [PaymentMethodId]) REFERENCES [pay].[PaymentMethod] ([CompanyId], [Id]);
ALTER TABLE [pay].[SupplierPayment] WITH CHECK ADD CONSTRAINT [FK_pay_SupplierPayment__CashBankAccountId] FOREIGN KEY ([CompanyId], [CashBankAccountId]) REFERENCES [cb].[CashBankAccount] ([CompanyId], [Id]);
ALTER TABLE [pay].[SupplierPayment] WITH CHECK ADD CONSTRAINT [FK_pay_SupplierPayment__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseOrder] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseOrder__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [pur].[PurchaseOrder] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseOrder__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseOrder] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseOrder__SupplierId] FOREIGN KEY ([CompanyId], [SupplierId]) REFERENCES [par].[Supplier] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseOrder] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseOrder__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseOrder] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseOrder__CurrencyId] FOREIGN KEY ([CurrencyId]) REFERENCES [core].[Currency] ([Id]);
ALTER TABLE [pur].[PurchaseOrderLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseOrderLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [pur].[PurchaseOrderLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseOrderLine__PurchaseOrderId] FOREIGN KEY ([CompanyId], [PurchaseOrderId]) REFERENCES [pur].[PurchaseOrder] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseOrderLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseOrderLine__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseOrderLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseOrderLine__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseOrderLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseOrderLine__TaxRateId] FOREIGN KEY ([CompanyId], [TaxRateId]) REFERENCES [cat].[TaxRate] ([CompanyId], [Id]);
ALTER TABLE [pur].[GoodsReceipt] WITH CHECK ADD CONSTRAINT [FK_pur_GoodsReceipt__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [pur].[GoodsReceipt] WITH CHECK ADD CONSTRAINT [FK_pur_GoodsReceipt__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [pur].[GoodsReceipt] WITH CHECK ADD CONSTRAINT [FK_pur_GoodsReceipt__SupplierId] FOREIGN KEY ([CompanyId], [SupplierId]) REFERENCES [par].[Supplier] ([CompanyId], [Id]);
ALTER TABLE [pur].[GoodsReceipt] WITH CHECK ADD CONSTRAINT [FK_pur_GoodsReceipt__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [pur].[GoodsReceipt] WITH CHECK ADD CONSTRAINT [FK_pur_GoodsReceipt__PurchaseOrderId] FOREIGN KEY ([CompanyId], [PurchaseOrderId]) REFERENCES [pur].[PurchaseOrder] ([CompanyId], [Id]);
ALTER TABLE [pur].[GoodsReceiptLine] WITH CHECK ADD CONSTRAINT [FK_pur_GoodsReceiptLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [pur].[GoodsReceiptLine] WITH CHECK ADD CONSTRAINT [FK_pur_GoodsReceiptLine__GoodsReceiptId] FOREIGN KEY ([CompanyId], [GoodsReceiptId]) REFERENCES [pur].[GoodsReceipt] ([CompanyId], [Id]);
ALTER TABLE [pur].[GoodsReceiptLine] WITH CHECK ADD CONSTRAINT [FK_pur_GoodsReceiptLine__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [pur].[GoodsReceiptLine] WITH CHECK ADD CONSTRAINT [FK_pur_GoodsReceiptLine__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [pur].[GoodsReceiptLine] WITH CHECK ADD CONSTRAINT [FK_pur_GoodsReceiptLine__TaxRateId] FOREIGN KEY ([CompanyId], [TaxRateId]) REFERENCES [cat].[TaxRate] ([CompanyId], [Id]);
ALTER TABLE [pur].[GoodsReceiptLine] WITH CHECK ADD CONSTRAINT [FK_pur_GoodsReceiptLine__PurchaseOrderLineId] FOREIGN KEY ([CompanyId], [PurchaseOrderLineId]) REFERENCES [pur].[PurchaseOrderLine] ([CompanyId], [Id]);
ALTER TABLE [pur].[GoodsReceiptLine] WITH CHECK ADD CONSTRAINT [FK_pur_GoodsReceiptLine__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseInvoice] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseInvoice__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [pur].[PurchaseInvoice] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseInvoice__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseInvoice] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseInvoice__SupplierId] FOREIGN KEY ([CompanyId], [SupplierId]) REFERENCES [par].[Supplier] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseInvoice] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseInvoice__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseInvoice] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseInvoice__PurchaseOrderId] FOREIGN KEY ([CompanyId], [PurchaseOrderId]) REFERENCES [pur].[PurchaseOrder] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseInvoice] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseInvoice__GoodsReceiptId] FOREIGN KEY ([CompanyId], [GoodsReceiptId]) REFERENCES [pur].[GoodsReceipt] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseInvoice] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseInvoice__CurrencyId] FOREIGN KEY ([CurrencyId]) REFERENCES [core].[Currency] ([Id]);
ALTER TABLE [pur].[PurchaseInvoice] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseInvoice__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseInvoiceLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseInvoiceLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [pur].[PurchaseInvoiceLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseInvoiceLine__PurchaseInvoiceId] FOREIGN KEY ([CompanyId], [PurchaseInvoiceId]) REFERENCES [pur].[PurchaseInvoice] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseInvoiceLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseInvoiceLine__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseInvoiceLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseInvoiceLine__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseInvoiceLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseInvoiceLine__TaxRateId] FOREIGN KEY ([CompanyId], [TaxRateId]) REFERENCES [cat].[TaxRate] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseInvoiceLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseInvoiceLine__GoodsReceiptLineId] FOREIGN KEY ([CompanyId], [GoodsReceiptLineId]) REFERENCES [pur].[GoodsReceiptLine] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseInvoiceLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseInvoiceLine__PurchaseOrderLineId] FOREIGN KEY ([CompanyId], [PurchaseOrderLineId]) REFERENCES [pur].[PurchaseOrderLine] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseInvoiceLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseInvoiceLine__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseReturn] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseReturn__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [pur].[PurchaseReturn] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseReturn__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseReturn] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseReturn__SupplierId] FOREIGN KEY ([CompanyId], [SupplierId]) REFERENCES [par].[Supplier] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseReturn] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseReturn__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseReturn] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseReturn__PurchaseInvoiceId] FOREIGN KEY ([CompanyId], [PurchaseInvoiceId]) REFERENCES [pur].[PurchaseInvoice] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseReturn] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseReturn__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseReturnLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseReturnLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [pur].[PurchaseReturnLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseReturnLine__PurchaseReturnId] FOREIGN KEY ([CompanyId], [PurchaseReturnId]) REFERENCES [pur].[PurchaseReturn] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseReturnLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseReturnLine__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseReturnLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseReturnLine__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseReturnLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseReturnLine__TaxRateId] FOREIGN KEY ([CompanyId], [TaxRateId]) REFERENCES [cat].[TaxRate] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseReturnLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseReturnLine__PurchaseInvoiceLineId] FOREIGN KEY ([CompanyId], [PurchaseInvoiceLineId]) REFERENCES [pur].[PurchaseInvoiceLine] ([CompanyId], [Id]);
ALTER TABLE [pur].[PurchaseReturnLine] WITH CHECK ADD CONSTRAINT [FK_pur_PurchaseReturnLine__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [pay].[SupplierPaymentAllocation] WITH CHECK ADD CONSTRAINT [FK_pay_SupplierPaymentAllocation__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [pay].[SupplierPaymentAllocation] WITH CHECK ADD CONSTRAINT [FK_pay_SupplierPaymentAllocation__PaymentId] FOREIGN KEY ([CompanyId], [PaymentId]) REFERENCES [pay].[SupplierPayment] ([CompanyId], [Id]);
ALTER TABLE [pay].[SupplierPaymentAllocation] WITH CHECK ADD CONSTRAINT [FK_pay_SupplierPaymentAllocation__PurchaseInvoiceId] FOREIGN KEY ([CompanyId], [PurchaseInvoiceId]) REFERENCES [pur].[PurchaseInvoice] ([CompanyId], [Id]);
ALTER TABLE [exp].[ExpenseCategory] WITH CHECK ADD CONSTRAINT [FK_exp_ExpenseCategory__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [exp].[ExpenseCategory] WITH CHECK ADD CONSTRAINT [FK_exp_ExpenseCategory__ExpenseAccountId] FOREIGN KEY ([CompanyId], [ExpenseAccountId]) REFERENCES [acc].[Account] ([CompanyId], [Id]);
ALTER TABLE [exp].[Expense] WITH CHECK ADD CONSTRAINT [FK_exp_Expense__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [exp].[Expense] WITH CHECK ADD CONSTRAINT [FK_exp_Expense__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [exp].[Expense] WITH CHECK ADD CONSTRAINT [FK_exp_Expense__FactoryId] FOREIGN KEY ([CompanyId], [FactoryId]) REFERENCES [org].[Factory] ([CompanyId], [Id]);
ALTER TABLE [exp].[Expense] WITH CHECK ADD CONSTRAINT [FK_exp_Expense__ExpenseCategoryId] FOREIGN KEY ([CompanyId], [ExpenseCategoryId]) REFERENCES [exp].[ExpenseCategory] ([CompanyId], [Id]);
ALTER TABLE [exp].[Expense] WITH CHECK ADD CONSTRAINT [FK_exp_Expense__SupplierId] FOREIGN KEY ([CompanyId], [SupplierId]) REFERENCES [par].[Supplier] ([CompanyId], [Id]);
ALTER TABLE [exp].[Expense] WITH CHECK ADD CONSTRAINT [FK_exp_Expense__PaymentMethodId] FOREIGN KEY ([CompanyId], [PaymentMethodId]) REFERENCES [pay].[PaymentMethod] ([CompanyId], [Id]);
ALTER TABLE [exp].[Expense] WITH CHECK ADD CONSTRAINT [FK_exp_Expense__CashBankAccountId] FOREIGN KEY ([CompanyId], [CashBankAccountId]) REFERENCES [cb].[CashBankAccount] ([CompanyId], [Id]);
ALTER TABLE [exp].[Expense] WITH CHECK ADD CONSTRAINT [FK_exp_Expense__CostCenterId] FOREIGN KEY ([CompanyId], [CostCenterId]) REFERENCES [acc].[CostCenter] ([CompanyId], [Id]);
ALTER TABLE [exp].[Expense] WITH CHECK ADD CONSTRAINT [FK_exp_Expense__ProjectId] FOREIGN KEY ([CompanyId], [ProjectId]) REFERENCES [proj].[Project] ([CompanyId], [Id]);
ALTER TABLE [exp].[Expense] WITH CHECK ADD CONSTRAINT [FK_exp_Expense__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [exp].[IncomeCategory] WITH CHECK ADD CONSTRAINT [FK_exp_IncomeCategory__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [exp].[IncomeCategory] WITH CHECK ADD CONSTRAINT [FK_exp_IncomeCategory__IncomeAccountId] FOREIGN KEY ([CompanyId], [IncomeAccountId]) REFERENCES [acc].[Account] ([CompanyId], [Id]);
ALTER TABLE [exp].[IncomeEntry] WITH CHECK ADD CONSTRAINT [FK_exp_IncomeEntry__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [exp].[IncomeEntry] WITH CHECK ADD CONSTRAINT [FK_exp_IncomeEntry__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [exp].[IncomeEntry] WITH CHECK ADD CONSTRAINT [FK_exp_IncomeEntry__IncomeCategoryId] FOREIGN KEY ([CompanyId], [IncomeCategoryId]) REFERENCES [exp].[IncomeCategory] ([CompanyId], [Id]);
ALTER TABLE [exp].[IncomeEntry] WITH CHECK ADD CONSTRAINT [FK_exp_IncomeEntry__PaymentMethodId] FOREIGN KEY ([CompanyId], [PaymentMethodId]) REFERENCES [pay].[PaymentMethod] ([CompanyId], [Id]);
ALTER TABLE [exp].[IncomeEntry] WITH CHECK ADD CONSTRAINT [FK_exp_IncomeEntry__CashBankAccountId] FOREIGN KEY ([CompanyId], [CashBankAccountId]) REFERENCES [cb].[CashBankAccount] ([CompanyId], [Id]);
ALTER TABLE [exp].[IncomeEntry] WITH CHECK ADD CONSTRAINT [FK_exp_IncomeEntry__ProjectId] FOREIGN KEY ([CompanyId], [ProjectId]) REFERENCES [proj].[Project] ([CompanyId], [Id]);
ALTER TABLE [exp].[IncomeEntry] WITH CHECK ADD CONSTRAINT [FK_exp_IncomeEntry__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [mfg].[WorkCenter] WITH CHECK ADD CONSTRAINT [FK_mfg_WorkCenter__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [mfg].[WorkCenter] WITH CHECK ADD CONSTRAINT [FK_mfg_WorkCenter__FactoryId] FOREIGN KEY ([CompanyId], [FactoryId]) REFERENCES [org].[Factory] ([CompanyId], [Id]);
ALTER TABLE [mfg].[Operation] WITH CHECK ADD CONSTRAINT [FK_mfg_Operation__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [mfg].[Operation] WITH CHECK ADD CONSTRAINT [FK_mfg_Operation__DefaultWorkCenterId] FOREIGN KEY ([CompanyId], [DefaultWorkCenterId]) REFERENCES [mfg].[WorkCenter] ([CompanyId], [Id]);
ALTER TABLE [mfg].[Bom] WITH CHECK ADD CONSTRAINT [FK_mfg_Bom__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [mfg].[Bom] WITH CHECK ADD CONSTRAINT [FK_mfg_Bom__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [mfg].[Bom] WITH CHECK ADD CONSTRAINT [FK_mfg_Bom__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [mfg].[BomLine] WITH CHECK ADD CONSTRAINT [FK_mfg_BomLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [mfg].[BomLine] WITH CHECK ADD CONSTRAINT [FK_mfg_BomLine__BomId] FOREIGN KEY ([CompanyId], [BomId]) REFERENCES [mfg].[Bom] ([CompanyId], [Id]);
ALTER TABLE [mfg].[BomLine] WITH CHECK ADD CONSTRAINT [FK_mfg_BomLine__ComponentVariantId] FOREIGN KEY ([CompanyId], [ComponentVariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [mfg].[BomLine] WITH CHECK ADD CONSTRAINT [FK_mfg_BomLine__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [mfg].[BomLine] WITH CHECK ADD CONSTRAINT [FK_mfg_BomLine__SubBomId] FOREIGN KEY ([CompanyId], [SubBomId]) REFERENCES [mfg].[Bom] ([CompanyId], [Id]);
ALTER TABLE [mfg].[BomOperation] WITH CHECK ADD CONSTRAINT [FK_mfg_BomOperation__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [mfg].[BomOperation] WITH CHECK ADD CONSTRAINT [FK_mfg_BomOperation__BomId] FOREIGN KEY ([CompanyId], [BomId]) REFERENCES [mfg].[Bom] ([CompanyId], [Id]);
ALTER TABLE [mfg].[BomOperation] WITH CHECK ADD CONSTRAINT [FK_mfg_BomOperation__OperationId] FOREIGN KEY ([CompanyId], [OperationId]) REFERENCES [mfg].[Operation] ([CompanyId], [Id]);
ALTER TABLE [mfg].[BomOperation] WITH CHECK ADD CONSTRAINT [FK_mfg_BomOperation__WorkCenterId] FOREIGN KEY ([CompanyId], [WorkCenterId]) REFERENCES [mfg].[WorkCenter] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionPlan] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionPlan__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [mfg].[ProductionPlan] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionPlan__FactoryId] FOREIGN KEY ([CompanyId], [FactoryId]) REFERENCES [org].[Factory] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionPlanLine] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionPlanLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [mfg].[ProductionPlanLine] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionPlanLine__PlanId] FOREIGN KEY ([CompanyId], [PlanId]) REFERENCES [mfg].[ProductionPlan] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionPlanLine] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionPlanLine__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionPlanLine] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionPlanLine__BomId] FOREIGN KEY ([CompanyId], [BomId]) REFERENCES [mfg].[Bom] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionPlanLine] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionPlanLine__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionPlanLine] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionPlanLine__SalesOrderId] FOREIGN KEY ([CompanyId], [SalesOrderId]) REFERENCES [sal].[SalesOrder] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionPlanLine] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionPlanLine__CustomOrderItemId] FOREIGN KEY ([CompanyId], [CustomOrderItemId]) REFERENCES [cus].[CustomOrderItem] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionOrder] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionOrder__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [mfg].[ProductionOrder] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionOrder__FactoryId] FOREIGN KEY ([CompanyId], [FactoryId]) REFERENCES [org].[Factory] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionOrder] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionOrder__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionOrder] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionOrder__BomId] FOREIGN KEY ([CompanyId], [BomId]) REFERENCES [mfg].[Bom] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionOrder] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionOrder__PlanId] FOREIGN KEY ([CompanyId], [PlanId]) REFERENCES [mfg].[ProductionPlan] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionOrder] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionOrder__SalesOrderId] FOREIGN KEY ([CompanyId], [SalesOrderId]) REFERENCES [sal].[SalesOrder] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionOrder] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionOrder__CustomOrderItemId] FOREIGN KEY ([CompanyId], [CustomOrderItemId]) REFERENCES [cus].[CustomOrderItem] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionOrder] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionOrder__ProjectId] FOREIGN KEY ([CompanyId], [ProjectId]) REFERENCES [proj].[Project] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionOrder] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionOrder__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionOrder] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionOrder__MaterialWarehouseId] FOREIGN KEY ([CompanyId], [MaterialWarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionOrder] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionOrder__OutputWarehouseId] FOREIGN KEY ([CompanyId], [OutputWarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionOrderMaterial] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionOrderMaterial__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [mfg].[ProductionOrderMaterial] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionOrderMaterial__ProductionOrderId] FOREIGN KEY ([CompanyId], [ProductionOrderId]) REFERENCES [mfg].[ProductionOrder] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionOrderMaterial] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionOrderMaterial__ComponentVariantId] FOREIGN KEY ([CompanyId], [ComponentVariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionOrderMaterial] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionOrderMaterial__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [mfg].[MaterialIssue] WITH CHECK ADD CONSTRAINT [FK_mfg_MaterialIssue__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [mfg].[MaterialIssue] WITH CHECK ADD CONSTRAINT [FK_mfg_MaterialIssue__ProductionOrderId] FOREIGN KEY ([CompanyId], [ProductionOrderId]) REFERENCES [mfg].[ProductionOrder] ([CompanyId], [Id]);
ALTER TABLE [mfg].[MaterialIssue] WITH CHECK ADD CONSTRAINT [FK_mfg_MaterialIssue__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [mfg].[MaterialIssue] WITH CHECK ADD CONSTRAINT [FK_mfg_MaterialIssue__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [mfg].[MaterialIssueLine] WITH CHECK ADD CONSTRAINT [FK_mfg_MaterialIssueLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [mfg].[MaterialIssueLine] WITH CHECK ADD CONSTRAINT [FK_mfg_MaterialIssueLine__MaterialIssueId] FOREIGN KEY ([CompanyId], [MaterialIssueId]) REFERENCES [mfg].[MaterialIssue] ([CompanyId], [Id]);
ALTER TABLE [mfg].[MaterialIssueLine] WITH CHECK ADD CONSTRAINT [FK_mfg_MaterialIssueLine__ProductionOrderMaterialId] FOREIGN KEY ([CompanyId], [ProductionOrderMaterialId]) REFERENCES [mfg].[ProductionOrderMaterial] ([CompanyId], [Id]);
ALTER TABLE [mfg].[MaterialIssueLine] WITH CHECK ADD CONSTRAINT [FK_mfg_MaterialIssueLine__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [mfg].[MaterialIssueLine] WITH CHECK ADD CONSTRAINT [FK_mfg_MaterialIssueLine__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [mfg].[MaterialIssueLine] WITH CHECK ADD CONSTRAINT [FK_mfg_MaterialIssueLine__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionReceipt] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionReceipt__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [mfg].[ProductionReceipt] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionReceipt__ProductionOrderId] FOREIGN KEY ([CompanyId], [ProductionOrderId]) REFERENCES [mfg].[ProductionOrder] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionReceipt] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionReceipt__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionReceipt] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionReceipt__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionReceipt] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionReceipt__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [mfg].[LabourLog] WITH CHECK ADD CONSTRAINT [FK_mfg_LabourLog__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [mfg].[LabourLog] WITH CHECK ADD CONSTRAINT [FK_mfg_LabourLog__ProductionOrderId] FOREIGN KEY ([CompanyId], [ProductionOrderId]) REFERENCES [mfg].[ProductionOrder] ([CompanyId], [Id]);
ALTER TABLE [mfg].[LabourLog] WITH CHECK ADD CONSTRAINT [FK_mfg_LabourLog__BomOperationId] FOREIGN KEY ([CompanyId], [BomOperationId]) REFERENCES [mfg].[BomOperation] ([CompanyId], [Id]);
ALTER TABLE [mfg].[LabourLog] WITH CHECK ADD CONSTRAINT [FK_mfg_LabourLog__OperationId] FOREIGN KEY ([CompanyId], [OperationId]) REFERENCES [mfg].[Operation] ([CompanyId], [Id]);
ALTER TABLE [mfg].[LabourLog] WITH CHECK ADD CONSTRAINT [FK_mfg_LabourLog__WorkCenterId] FOREIGN KEY ([CompanyId], [WorkCenterId]) REFERENCES [mfg].[WorkCenter] ([CompanyId], [Id]);
ALTER TABLE [mfg].[LabourLog] WITH CHECK ADD CONSTRAINT [FK_mfg_LabourLog__EmployeeId] FOREIGN KEY ([CompanyId], [EmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [mfg].[WastageRecord] WITH CHECK ADD CONSTRAINT [FK_mfg_WastageRecord__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [mfg].[WastageRecord] WITH CHECK ADD CONSTRAINT [FK_mfg_WastageRecord__ProductionOrderId] FOREIGN KEY ([CompanyId], [ProductionOrderId]) REFERENCES [mfg].[ProductionOrder] ([CompanyId], [Id]);
ALTER TABLE [mfg].[WastageRecord] WITH CHECK ADD CONSTRAINT [FK_mfg_WastageRecord__FactoryId] FOREIGN KEY ([CompanyId], [FactoryId]) REFERENCES [org].[Factory] ([CompanyId], [Id]);
ALTER TABLE [mfg].[WastageRecord] WITH CHECK ADD CONSTRAINT [FK_mfg_WastageRecord__WarehouseId] FOREIGN KEY ([CompanyId], [WarehouseId]) REFERENCES [org].[Warehouse] ([CompanyId], [Id]);
ALTER TABLE [mfg].[WastageRecord] WITH CHECK ADD CONSTRAINT [FK_mfg_WastageRecord__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [mfg].[WastageRecord] WITH CHECK ADD CONSTRAINT [FK_mfg_WastageRecord__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [mfg].[WastageRecord] WITH CHECK ADD CONSTRAINT [FK_mfg_WastageRecord__UnitId] FOREIGN KEY ([CompanyId], [UnitId]) REFERENCES [cat].[Unit] ([CompanyId], [Id]);
ALTER TABLE [mfg].[WastageRecord] WITH CHECK ADD CONSTRAINT [FK_mfg_WastageRecord__OperationId] FOREIGN KEY ([CompanyId], [OperationId]) REFERENCES [mfg].[Operation] ([CompanyId], [Id]);
ALTER TABLE [mfg].[WastageRecord] WITH CHECK ADD CONSTRAINT [FK_mfg_WastageRecord__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [mfg].[ProductionCostLine] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionCostLine__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [mfg].[ProductionCostLine] WITH CHECK ADD CONSTRAINT [FK_mfg_ProductionCostLine__ProductionOrderId] FOREIGN KEY ([CompanyId], [ProductionOrderId]) REFERENCES [mfg].[ProductionOrder] ([CompanyId], [Id]);
ALTER TABLE [qc].[Checkpoint] WITH CHECK ADD CONSTRAINT [FK_qc_Checkpoint__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [qc].[Checkpoint] WITH CHECK ADD CONSTRAINT [FK_qc_Checkpoint__CategoryId] FOREIGN KEY ([CompanyId], [CategoryId]) REFERENCES [cat].[Category] ([CompanyId], [Id]);
ALTER TABLE [qc].[Checkpoint] WITH CHECK ADD CONSTRAINT [FK_qc_Checkpoint__OperationId] FOREIGN KEY ([CompanyId], [OperationId]) REFERENCES [mfg].[Operation] ([CompanyId], [Id]);
ALTER TABLE [qc].[Inspection] WITH CHECK ADD CONSTRAINT [FK_qc_Inspection__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [qc].[Inspection] WITH CHECK ADD CONSTRAINT [FK_qc_Inspection__VariantId] FOREIGN KEY ([CompanyId], [VariantId]) REFERENCES [cat].[ProductVariant] ([CompanyId], [Id]);
ALTER TABLE [qc].[Inspection] WITH CHECK ADD CONSTRAINT [FK_qc_Inspection__ProductionOrderId] FOREIGN KEY ([CompanyId], [ProductionOrderId]) REFERENCES [mfg].[ProductionOrder] ([CompanyId], [Id]);
ALTER TABLE [qc].[Inspection] WITH CHECK ADD CONSTRAINT [FK_qc_Inspection__GoodsReceiptId] FOREIGN KEY ([CompanyId], [GoodsReceiptId]) REFERENCES [pur].[GoodsReceipt] ([CompanyId], [Id]);
ALTER TABLE [qc].[Inspection] WITH CHECK ADD CONSTRAINT [FK_qc_Inspection__BatchId] FOREIGN KEY ([CompanyId], [BatchId]) REFERENCES [inv].[Batch] ([CompanyId], [Id]);
ALTER TABLE [qc].[Inspection] WITH CHECK ADD CONSTRAINT [FK_qc_Inspection__InspectorEmployeeId] FOREIGN KEY ([CompanyId], [InspectorEmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [qc].[InspectionResult] WITH CHECK ADD CONSTRAINT [FK_qc_InspectionResult__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [qc].[InspectionResult] WITH CHECK ADD CONSTRAINT [FK_qc_InspectionResult__InspectionId] FOREIGN KEY ([CompanyId], [InspectionId]) REFERENCES [qc].[Inspection] ([CompanyId], [Id]);
ALTER TABLE [qc].[InspectionResult] WITH CHECK ADD CONSTRAINT [FK_qc_InspectionResult__CheckpointId] FOREIGN KEY ([CompanyId], [CheckpointId]) REFERENCES [qc].[Checkpoint] ([CompanyId], [Id]);
ALTER TABLE [ins].[InstallmentPlan] WITH CHECK ADD CONSTRAINT [FK_ins_InstallmentPlan__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [ins].[Loan] WITH CHECK ADD CONSTRAINT [FK_ins_Loan__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [ins].[Loan] WITH CHECK ADD CONSTRAINT [FK_ins_Loan__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [ins].[Loan] WITH CHECK ADD CONSTRAINT [FK_ins_Loan__CustomerId] FOREIGN KEY ([CompanyId], [CustomerId]) REFERENCES [par].[Customer] ([CompanyId], [Id]);
ALTER TABLE [ins].[Loan] WITH CHECK ADD CONSTRAINT [FK_ins_Loan__SalesInvoiceId] FOREIGN KEY ([CompanyId], [SalesInvoiceId]) REFERENCES [sal].[SalesInvoice] ([CompanyId], [Id]);
ALTER TABLE [ins].[Loan] WITH CHECK ADD CONSTRAINT [FK_ins_Loan__PlanId] FOREIGN KEY ([CompanyId], [PlanId]) REFERENCES [ins].[InstallmentPlan] ([CompanyId], [Id]);
ALTER TABLE [ins].[Loan] WITH CHECK ADD CONSTRAINT [FK_ins_Loan__BookingJournalEntryId] FOREIGN KEY ([CompanyId], [BookingJournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [ins].[LoanGuarantor] WITH CHECK ADD CONSTRAINT [FK_ins_LoanGuarantor__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [ins].[LoanGuarantor] WITH CHECK ADD CONSTRAINT [FK_ins_LoanGuarantor__LoanId] FOREIGN KEY ([CompanyId], [LoanId]) REFERENCES [ins].[Loan] ([CompanyId], [Id]);
ALTER TABLE [ins].[LoanGuarantor] WITH CHECK ADD CONSTRAINT [FK_ins_LoanGuarantor__CustomerId] FOREIGN KEY ([CompanyId], [CustomerId]) REFERENCES [par].[Customer] ([CompanyId], [Id]);
ALTER TABLE [ins].[InstallmentSchedule] WITH CHECK ADD CONSTRAINT [FK_ins_InstallmentSchedule__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [ins].[InstallmentSchedule] WITH CHECK ADD CONSTRAINT [FK_ins_InstallmentSchedule__LoanId] FOREIGN KEY ([CompanyId], [LoanId]) REFERENCES [ins].[Loan] ([CompanyId], [Id]);
ALTER TABLE [ins].[LoanCollection] WITH CHECK ADD CONSTRAINT [FK_ins_LoanCollection__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [ins].[LoanCollection] WITH CHECK ADD CONSTRAINT [FK_ins_LoanCollection__LoanId] FOREIGN KEY ([CompanyId], [LoanId]) REFERENCES [ins].[Loan] ([CompanyId], [Id]);
ALTER TABLE [ins].[LoanCollection] WITH CHECK ADD CONSTRAINT [FK_ins_LoanCollection__ReceiptId] FOREIGN KEY ([CompanyId], [ReceiptId]) REFERENCES [pay].[CustomerReceipt] ([CompanyId], [Id]);
ALTER TABLE [ins].[LoanCollection] WITH CHECK ADD CONSTRAINT [FK_ins_LoanCollection__CollectedByEmployeeId] FOREIGN KEY ([CompanyId], [CollectedByEmployeeId]) REFERENCES [hr].[Employee] ([CompanyId], [Id]);
ALTER TABLE [ins].[LoanCollection] WITH CHECK ADD CONSTRAINT [FK_ins_LoanCollection__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [ins].[CollectionAllocation] WITH CHECK ADD CONSTRAINT [FK_ins_CollectionAllocation__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [ins].[CollectionAllocation] WITH CHECK ADD CONSTRAINT [FK_ins_CollectionAllocation__CollectionId] FOREIGN KEY ([CompanyId], [CollectionId]) REFERENCES [ins].[LoanCollection] ([CompanyId], [Id]);
ALTER TABLE [ins].[CollectionAllocation] WITH CHECK ADD CONSTRAINT [FK_ins_CollectionAllocation__ScheduleId] FOREIGN KEY ([CompanyId], [ScheduleId]) REFERENCES [ins].[InstallmentSchedule] ([CompanyId], [Id]);
ALTER TABLE [ins].[LateFeeCharge] WITH CHECK ADD CONSTRAINT [FK_ins_LateFeeCharge__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [ins].[LateFeeCharge] WITH CHECK ADD CONSTRAINT [FK_ins_LateFeeCharge__LoanId] FOREIGN KEY ([CompanyId], [LoanId]) REFERENCES [ins].[Loan] ([CompanyId], [Id]);
ALTER TABLE [ins].[LateFeeCharge] WITH CHECK ADD CONSTRAINT [FK_ins_LateFeeCharge__ScheduleId] FOREIGN KEY ([CompanyId], [ScheduleId]) REFERENCES [ins].[InstallmentSchedule] ([CompanyId], [Id]);
ALTER TABLE [ins].[LateFeeCharge] WITH CHECK ADD CONSTRAINT [FK_ins_LateFeeCharge__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [ins].[LoanAdvanceTransaction] WITH CHECK ADD CONSTRAINT [FK_ins_LoanAdvanceTransaction__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [ins].[LoanAdvanceTransaction] WITH CHECK ADD CONSTRAINT [FK_ins_LoanAdvanceTransaction__LoanId] FOREIGN KEY ([CompanyId], [LoanId]) REFERENCES [ins].[Loan] ([CompanyId], [Id]);
ALTER TABLE [ins].[LoanAdvanceTransaction] WITH CHECK ADD CONSTRAINT [FK_ins_LoanAdvanceTransaction__CollectionId] FOREIGN KEY ([CompanyId], [CollectionId]) REFERENCES [ins].[LoanCollection] ([CompanyId], [Id]);
ALTER TABLE [ins].[EarlySettlement] WITH CHECK ADD CONSTRAINT [FK_ins_EarlySettlement__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [ins].[EarlySettlement] WITH CHECK ADD CONSTRAINT [FK_ins_EarlySettlement__LoanId] FOREIGN KEY ([CompanyId], [LoanId]) REFERENCES [ins].[Loan] ([CompanyId], [Id]);
ALTER TABLE [ins].[EarlySettlement] WITH CHECK ADD CONSTRAINT [FK_ins_EarlySettlement__CollectionId] FOREIGN KEY ([CompanyId], [CollectionId]) REFERENCES [ins].[LoanCollection] ([CompanyId], [Id]);
ALTER TABLE [ins].[EarlySettlement] WITH CHECK ADD CONSTRAINT [FK_ins_EarlySettlement__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [ins].[LoanAdjustment] WITH CHECK ADD CONSTRAINT [FK_ins_LoanAdjustment__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [ins].[LoanAdjustment] WITH CHECK ADD CONSTRAINT [FK_ins_LoanAdjustment__LoanId] FOREIGN KEY ([CompanyId], [LoanId]) REFERENCES [ins].[Loan] ([CompanyId], [Id]);
ALTER TABLE [ins].[LoanAdjustment] WITH CHECK ADD CONSTRAINT [FK_ins_LoanAdjustment__JournalEntryId] FOREIGN KEY ([CompanyId], [JournalEntryId]) REFERENCES [acc].[JournalEntry] ([CompanyId], [Id]);
ALTER TABLE [sys].[CompanySetting] WITH CHECK ADD CONSTRAINT [FK_sys_CompanySetting__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sys].[CompanySetting] WITH CHECK ADD CONSTRAINT [FK_sys_CompanySetting__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [sys].[NumberSequence] WITH CHECK ADD CONSTRAINT [FK_sys_NumberSequence__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sys].[NumberSequence] WITH CHECK ADD CONSTRAINT [FK_sys_NumberSequence__BranchId] FOREIGN KEY ([CompanyId], [BranchId]) REFERENCES [org].[Branch] ([CompanyId], [Id]);
ALTER TABLE [sys].[Translation] WITH CHECK ADD CONSTRAINT [FK_sys_Translation__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sys].[AuditLog] WITH CHECK ADD CONSTRAINT [FK_sys_AuditLog__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sys].[IdempotencyKey] WITH CHECK ADD CONSTRAINT [FK_sys_IdempotencyKey__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sys].[Attachment] WITH CHECK ADD CONSTRAINT [FK_sys_Attachment__CompanyId] FOREIGN KEY ([CompanyId]) REFERENCES [org].[Company] ([Id]);
ALTER TABLE [sys].[RestoreRequest] WITH CHECK ADD CONSTRAINT [FK_sys_RestoreRequest__BackupJobId] FOREIGN KEY ([BackupJobId]) REFERENCES [sys].[BackupJob] ([Id]);
GO

-- ============================================================ 4. INDEXES
-- Unique business keys are company-scoped and filtered on IsDeleted = 0 where the table is soft-deleted.
-- FK-supporting indexes are generated for every FK; review with real workload in Phase 2 and drop unused ones.
CREATE UNIQUE NONCLUSTERED INDEX [UX_core_Currency__Code] ON [core].[Currency] ([Code]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_core_GeoDivision__Code] ON [core].[GeoDivision] ([Code]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_core_GeoDistrict__Code] ON [core].[GeoDistrict] ([Code]);
CREATE NONCLUSTERED INDEX [IX_core_GeoDistrict__DivisionId] ON [core].[GeoDistrict] ([DivisionId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_core_GeoUpazila__Code] ON [core].[GeoUpazila] ([Code]);
CREATE NONCLUSTERED INDEX [IX_core_GeoUpazila__DistrictId] ON [core].[GeoUpazila] ([DistrictId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_core_ExchangeRate__CompanyId_Id] ON [core].[ExchangeRate] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_core_ExchangeRate__FromCurrencyId_ToCurrencyId_RateDate] ON [core].[ExchangeRate] ([CompanyId], [FromCurrencyId], [ToCurrencyId], [RateDate]);
CREATE NONCLUSTERED INDEX [IX_core_ExchangeRate__ToCurrencyId] ON [core].[ExchangeRate] ([CompanyId], [ToCurrencyId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_org_BusinessType__Code] ON [org].[BusinessType] ([Code]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_org_Feature__Code] ON [org].[Feature] ([Code]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_org_BusinessTypeFeature__BusinessTypeId_FeatureId] ON [org].[BusinessTypeFeature] ([BusinessTypeId], [FeatureId]);
CREATE NONCLUSTERED INDEX [IX_org_BusinessTypeFeature__FeatureId] ON [org].[BusinessTypeFeature] ([FeatureId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_org_Company__Code] ON [org].[Company] ([Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_org_Company__BaseCurrencyId] ON [org].[Company] ([BaseCurrencyId]);
CREATE NONCLUSTERED INDEX [IX_org_Company__DistrictId] ON [org].[Company] ([DistrictId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_org_CompanyBusinessProfile__CompanyId_Id] ON [org].[CompanyBusinessProfile] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_org_CompanyBusinessProfile__BusinessTypeId] ON [org].[CompanyBusinessProfile] ([CompanyId], [BusinessTypeId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_org_CompanyFeature__CompanyId_Id] ON [org].[CompanyFeature] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_org_CompanyFeature__FeatureId] ON [org].[CompanyFeature] ([CompanyId], [FeatureId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_org_Branch__CompanyId_Id] ON [org].[Branch] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_org_Branch__Code] ON [org].[Branch] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_org_Branch__DistrictId] ON [org].[Branch] ([CompanyId], [DistrictId]);
CREATE NONCLUSTERED INDEX [IX_org_Branch__ManagerEmployeeId] ON [org].[Branch] ([CompanyId], [ManagerEmployeeId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_org_Factory__CompanyId_Id] ON [org].[Factory] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_org_Factory__Code] ON [org].[Factory] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_org_Factory__BranchId] ON [org].[Factory] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_org_Factory__ManagerEmployeeId] ON [org].[Factory] ([CompanyId], [ManagerEmployeeId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_org_Warehouse__CompanyId_Id] ON [org].[Warehouse] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_org_Warehouse__Code] ON [org].[Warehouse] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_org_Warehouse__BranchId] ON [org].[Warehouse] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_org_Warehouse__FactoryId] ON [org].[Warehouse] ([CompanyId], [FactoryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sec_User__NormalizedUserName] ON [sec].[User] ([NormalizedUserName]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_sec_User__Email] ON [sec].[User] ([Email]) WHERE [Email] IS NOT NULL AND [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_sec_User__DefaultCompanyId] ON [sec].[User] ([DefaultCompanyId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sec_UserCompany__UserId_CompanyId] ON [sec].[UserCompany] ([UserId], [CompanyId]);
CREATE NONCLUSTERED INDEX [IX_sec_UserCompany__CompanyId] ON [sec].[UserCompany] ([CompanyId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sec_Role__CompanyId_Id] ON [sec].[Role] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sec_Role__Code] ON [sec].[Role] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_sec_Permission__Code] ON [sec].[Permission] ([Code]);
CREATE NONCLUSTERED INDEX [IX_sec_Permission__FeatureId] ON [sec].[Permission] ([FeatureId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sec_RolePermission__CompanyId_Id] ON [sec].[RolePermission] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sec_RolePermission__RoleId_PermissionId] ON [sec].[RolePermission] ([CompanyId], [RoleId], [PermissionId]);
CREATE NONCLUSTERED INDEX [IX_sec_RolePermission__PermissionId] ON [sec].[RolePermission] ([CompanyId], [PermissionId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sec_UserRole__CompanyId_Id] ON [sec].[UserRole] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sec_UserRole__UserId_RoleId] ON [sec].[UserRole] ([CompanyId], [UserId], [RoleId]);
CREATE NONCLUSTERED INDEX [IX_sec_UserRole__RoleId] ON [sec].[UserRole] ([CompanyId], [RoleId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sec_UserBranchAccess__CompanyId_Id] ON [sec].[UserBranchAccess] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sec_UserBranchAccess__UserId_BranchId] ON [sec].[UserBranchAccess] ([CompanyId], [UserId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_sec_UserBranchAccess__BranchId] ON [sec].[UserBranchAccess] ([CompanyId], [BranchId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sec_RefreshToken__TokenHash] ON [sec].[RefreshToken] ([TokenHash]);
CREATE NONCLUSTERED INDEX [IX_sec_RefreshToken__UserId_ExpiresAt] ON [sec].[RefreshToken] ([UserId], [ExpiresAt]);
CREATE NONCLUSTERED INDEX [IX_sec_LoginHistory__UserId_OccurredAt] ON [sec].[LoginHistory] ([UserId], [OccurredAt]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_Unit__CompanyId_Id] ON [cat].[Unit] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_Unit__Code] ON [cat].[Unit] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_UnitConversion__CompanyId_Id] ON [cat].[UnitConversion] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_UnitConversion__FromUnitId_ToUnitId] ON [cat].[UnitConversion] ([CompanyId], [FromUnitId], [ToUnitId]);
CREATE NONCLUSTERED INDEX [IX_cat_UnitConversion__ToUnitId] ON [cat].[UnitConversion] ([CompanyId], [ToUnitId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_Brand__CompanyId_Id] ON [cat].[Brand] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_Brand__Code] ON [cat].[Brand] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_Category__CompanyId_Id] ON [cat].[Category] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_Category__Code] ON [cat].[Category] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_cat_Category__ParentId] ON [cat].[Category] ([CompanyId], [ParentId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_TaxRate__CompanyId_Id] ON [cat].[TaxRate] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_TaxRate__Code] ON [cat].[TaxRate] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_Product__CompanyId_Id] ON [cat].[Product] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_Product__Code] ON [cat].[Product] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_cat_Product__Name] ON [cat].[Product] ([CompanyId], [Name]);
CREATE NONCLUSTERED INDEX [IX_cat_Product__CategoryId] ON [cat].[Product] ([CompanyId], [CategoryId]);
CREATE NONCLUSTERED INDEX [IX_cat_Product__BrandId] ON [cat].[Product] ([CompanyId], [BrandId]);
CREATE NONCLUSTERED INDEX [IX_cat_Product__BaseUnitId] ON [cat].[Product] ([CompanyId], [BaseUnitId]);
CREATE NONCLUSTERED INDEX [IX_cat_Product__DefaultPurchaseUnitId] ON [cat].[Product] ([CompanyId], [DefaultPurchaseUnitId]);
CREATE NONCLUSTERED INDEX [IX_cat_Product__DefaultSalesUnitId] ON [cat].[Product] ([CompanyId], [DefaultSalesUnitId]);
CREATE NONCLUSTERED INDEX [IX_cat_Product__TaxRateId] ON [cat].[Product] ([CompanyId], [TaxRateId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_ProductAttribute__CompanyId_Id] ON [cat].[ProductAttribute] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_ProductAttribute__Code] ON [cat].[ProductAttribute] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_ProductAttributeValue__CompanyId_Id] ON [cat].[ProductAttributeValue] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_ProductAttributeValue__AttributeId_Value] ON [cat].[ProductAttributeValue] ([CompanyId], [AttributeId], [Value]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_ProductVariant__CompanyId_Id] ON [cat].[ProductVariant] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_ProductVariant__Sku] ON [cat].[ProductVariant] ([CompanyId], [Sku]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_cat_ProductVariant__ProductId_IsDefault] ON [cat].[ProductVariant] ([CompanyId], [ProductId], [IsDefault]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_ProductVariantAttribute__CompanyId_Id] ON [cat].[ProductVariantAttribute] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_ProductVariantAttribute__VariantId_AttributeId] ON [cat].[ProductVariantAttribute] ([CompanyId], [VariantId], [AttributeId]);
CREATE NONCLUSTERED INDEX [IX_cat_ProductVariantAttribute__AttributeId] ON [cat].[ProductVariantAttribute] ([CompanyId], [AttributeId]);
CREATE NONCLUSTERED INDEX [IX_cat_ProductVariantAttribute__AttributeValueId] ON [cat].[ProductVariantAttribute] ([CompanyId], [AttributeValueId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_ProductUnit__CompanyId_Id] ON [cat].[ProductUnit] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_ProductUnit__ProductId_UnitId] ON [cat].[ProductUnit] ([CompanyId], [ProductId], [UnitId]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_cat_ProductUnit__UnitId] ON [cat].[ProductUnit] ([CompanyId], [UnitId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_ProductBarcode__CompanyId_Id] ON [cat].[ProductBarcode] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cat_ProductBarcode__Barcode] ON [cat].[ProductBarcode] ([CompanyId], [Barcode]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_cat_ProductBarcode__VariantId] ON [cat].[ProductBarcode] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_cat_ProductBarcode__ProductUnitId] ON [cat].[ProductBarcode] ([CompanyId], [ProductUnitId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_FiscalYear__CompanyId_Id] ON [acc].[FiscalYear] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_FiscalYear__Name] ON [acc].[FiscalYear] ([CompanyId], [Name]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_FiscalPeriod__CompanyId_Id] ON [acc].[FiscalPeriod] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_FiscalPeriod__FiscalYearId_PeriodNo] ON [acc].[FiscalPeriod] ([CompanyId], [FiscalYearId], [PeriodNo]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_FiscalPeriod__StartDate] ON [acc].[FiscalPeriod] ([CompanyId], [StartDate]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_Account__CompanyId_Id] ON [acc].[Account] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_Account__Code] ON [acc].[Account] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_acc_Account__AccountClass_Code] ON [acc].[Account] ([CompanyId], [AccountClass], [Code]);
CREATE NONCLUSTERED INDEX [IX_acc_Account__ParentId] ON [acc].[Account] ([CompanyId], [ParentId]);
CREATE NONCLUSTERED INDEX [IX_acc_Account__CurrencyId] ON [acc].[Account] ([CompanyId], [CurrencyId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_CostCenter__CompanyId_Id] ON [acc].[CostCenter] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_CostCenter__Code] ON [acc].[CostCenter] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_acc_CostCenter__ParentId] ON [acc].[CostCenter] ([CompanyId], [ParentId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_AccountMapping__CompanyId_Id] ON [acc].[AccountMapping] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_AccountMapping__EventCode_BranchId_CategoryId_PaymentMethodId] ON [acc].[AccountMapping] ([CompanyId], [EventCode], [BranchId], [CategoryId], [PaymentMethodId]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_acc_AccountMapping__BranchId] ON [acc].[AccountMapping] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_acc_AccountMapping__CategoryId] ON [acc].[AccountMapping] ([CompanyId], [CategoryId]);
CREATE NONCLUSTERED INDEX [IX_acc_AccountMapping__PaymentMethodId] ON [acc].[AccountMapping] ([CompanyId], [PaymentMethodId]);
CREATE NONCLUSTERED INDEX [IX_acc_AccountMapping__AccountId] ON [acc].[AccountMapping] ([CompanyId], [AccountId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_JournalEntry__CompanyId_Id] ON [acc].[JournalEntry] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_JournalEntry__EntryNo] ON [acc].[JournalEntry] ([CompanyId], [EntryNo]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_JournalEntry__PostingKey] ON [acc].[JournalEntry] ([CompanyId], [PostingKey]) WHERE [PostingKey] IS NOT NULL;
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_JournalEntry__ReversalOfEntryId] ON [acc].[JournalEntry] ([CompanyId], [ReversalOfEntryId]) WHERE [ReversalOfEntryId] IS NOT NULL;
CREATE NONCLUSTERED INDEX [IX_acc_JournalEntry__EntryDate_Status] ON [acc].[JournalEntry] ([CompanyId], [EntryDate], [Status]);
CREATE NONCLUSTERED INDEX [IX_acc_JournalEntry__SourceType_SourceId] ON [acc].[JournalEntry] ([CompanyId], [SourceType], [SourceId]);
CREATE NONCLUSTERED INDEX [IX_acc_JournalEntry__FiscalPeriodId_Status] ON [acc].[JournalEntry] ([CompanyId], [FiscalPeriodId], [Status]);
CREATE NONCLUSTERED INDEX [IX_acc_JournalEntry__BranchId] ON [acc].[JournalEntry] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_acc_JournalEntry__CurrencyId] ON [acc].[JournalEntry] ([CompanyId], [CurrencyId]);
CREATE NONCLUSTERED INDEX [IX_acc_JournalEntry__ReversedByEntryId] ON [acc].[JournalEntry] ([CompanyId], [ReversedByEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_JournalLine__CompanyId_Id] ON [acc].[JournalLine] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_JournalLine__JournalEntryId_LineNo] ON [acc].[JournalLine] ([CompanyId], [JournalEntryId], [LineNo]);
CREATE NONCLUSTERED INDEX [IX_acc_JournalLine__AccountId_EntryDate] ON [acc].[JournalLine] ([CompanyId], [AccountId], [EntryDate]) INCLUDE ([Debit], [Credit]);
CREATE NONCLUSTERED INDEX [IX_acc_JournalLine__CustomerId_EntryDate] ON [acc].[JournalLine] ([CompanyId], [CustomerId], [EntryDate]) INCLUDE ([Debit], [Credit]);
CREATE NONCLUSTERED INDEX [IX_acc_JournalLine__SupplierId_EntryDate] ON [acc].[JournalLine] ([CompanyId], [SupplierId], [EntryDate]) INCLUDE ([Debit], [Credit]);
CREATE NONCLUSTERED INDEX [IX_acc_JournalLine__BranchId_EntryDate] ON [acc].[JournalLine] ([CompanyId], [BranchId], [EntryDate]);
CREATE NONCLUSTERED INDEX [IX_acc_JournalLine__CostCenterId] ON [acc].[JournalLine] ([CompanyId], [CostCenterId]);
CREATE NONCLUSTERED INDEX [IX_acc_JournalLine__ProjectId] ON [acc].[JournalLine] ([CompanyId], [ProjectId]);
CREATE NONCLUSTERED INDEX [IX_acc_JournalLine__EmployeeId] ON [acc].[JournalLine] ([CompanyId], [EmployeeId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_PostingLog__CompanyId_Id] ON [acc].[PostingLog] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_PostingLog__PostingKey] ON [acc].[PostingLog] ([CompanyId], [PostingKey]);
CREATE NONCLUSTERED INDEX [IX_acc_PostingLog__Status_CreatedAt] ON [acc].[PostingLog] ([CompanyId], [Status], [CreatedAt]);
CREATE NONCLUSTERED INDEX [IX_acc_PostingLog__JournalEntryId] ON [acc].[PostingLog] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_AccountPeriodBalance__CompanyId_Id] ON [acc].[AccountPeriodBalance] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_acc_AccountPeriodBalance__FiscalPeriodId_AccountId_BranchId] ON [acc].[AccountPeriodBalance] ([CompanyId], [FiscalPeriodId], [AccountId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_acc_AccountPeriodBalance__AccountId] ON [acc].[AccountPeriodBalance] ([CompanyId], [AccountId]);
CREATE NONCLUSTERED INDEX [IX_acc_AccountPeriodBalance__BranchId] ON [acc].[AccountPeriodBalance] ([CompanyId], [BranchId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cb_CashBankAccount__CompanyId_Id] ON [cb].[CashBankAccount] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cb_CashBankAccount__Code] ON [cb].[CashBankAccount] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_cb_CashBankAccount__BranchId] ON [cb].[CashBankAccount] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_cb_CashBankAccount__LedgerAccountId] ON [cb].[CashBankAccount] ([CompanyId], [LedgerAccountId]);
CREATE NONCLUSTERED INDEX [IX_cb_CashBankAccount__CurrencyId] ON [cb].[CashBankAccount] ([CompanyId], [CurrencyId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pay_PaymentMethod__CompanyId_Id] ON [pay].[PaymentMethod] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pay_PaymentMethod__Code] ON [pay].[PaymentMethod] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_pay_PaymentMethod__DefaultCashBankAccountId] ON [pay].[PaymentMethod] ([CompanyId], [DefaultCashBankAccountId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cb_FundTransfer__CompanyId_Id] ON [cb].[FundTransfer] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cb_FundTransfer__TransferNo] ON [cb].[FundTransfer] ([CompanyId], [TransferNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_cb_FundTransfer__FromAccountId] ON [cb].[FundTransfer] ([CompanyId], [FromAccountId]);
CREATE NONCLUSTERED INDEX [IX_cb_FundTransfer__ToAccountId] ON [cb].[FundTransfer] ([CompanyId], [ToAccountId]);
CREATE NONCLUSTERED INDEX [IX_cb_FundTransfer__JournalEntryId] ON [cb].[FundTransfer] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cb_BankReconciliation__CompanyId_Id] ON [cb].[BankReconciliation] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_cb_BankReconciliation__CashBankAccountId_StatementDate] ON [cb].[BankReconciliation] ([CompanyId], [CashBankAccountId], [StatementDate]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cb_BankReconciliationItem__CompanyId_Id] ON [cb].[BankReconciliationItem] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cb_BankReconciliationItem__ReconciliationId_JournalLineId] ON [cb].[BankReconciliationItem] ([CompanyId], [ReconciliationId], [JournalLineId]);
CREATE NONCLUSTERED INDEX [IX_cb_BankReconciliationItem__JournalLineId] ON [cb].[BankReconciliationItem] ([CompanyId], [JournalLineId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_prc_PriceList__CompanyId_Id] ON [prc].[PriceList] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_prc_PriceList__Code] ON [prc].[PriceList] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_prc_PriceList__CurrencyId] ON [prc].[PriceList] ([CompanyId], [CurrencyId]);
CREATE NONCLUSTERED INDEX [IX_prc_PriceList__BranchId] ON [prc].[PriceList] ([CompanyId], [BranchId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_prc_PriceListItem__CompanyId_Id] ON [prc].[PriceListItem] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_prc_PriceListItem__PriceListId_VariantId_UnitId_MinQty_ValidFrom] ON [prc].[PriceListItem] ([CompanyId], [PriceListId], [VariantId], [UnitId], [MinQty], [ValidFrom]);
CREATE NONCLUSTERED INDEX [IX_prc_PriceListItem__VariantId] ON [prc].[PriceListItem] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_prc_PriceListItem__UnitId] ON [prc].[PriceListItem] ([CompanyId], [UnitId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_prc_DiscountRule__CompanyId_Id] ON [prc].[DiscountRule] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_prc_DiscountRule__Code] ON [prc].[DiscountRule] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_par_CustomerGroup__CompanyId_Id] ON [par].[CustomerGroup] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_par_CustomerGroup__Code] ON [par].[CustomerGroup] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_par_CustomerGroup__DefaultPriceListId] ON [par].[CustomerGroup] ([CompanyId], [DefaultPriceListId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_par_SalesTerritory__CompanyId_Id] ON [par].[SalesTerritory] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_par_SalesTerritory__Code] ON [par].[SalesTerritory] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_par_SalesTerritory__ParentId] ON [par].[SalesTerritory] ([CompanyId], [ParentId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_par_Customer__CompanyId_Id] ON [par].[Customer] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_par_Customer__Code] ON [par].[Customer] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_par_Customer__Mobile] ON [par].[Customer] ([CompanyId], [Mobile]);
CREATE NONCLUSTERED INDEX [IX_par_Customer__Phone] ON [par].[Customer] ([CompanyId], [Phone]);
CREATE NONCLUSTERED INDEX [IX_par_Customer__Name] ON [par].[Customer] ([CompanyId], [Name]);
CREATE NONCLUSTERED INDEX [IX_par_Customer__CustomerGroupId] ON [par].[Customer] ([CompanyId], [CustomerGroupId]);
CREATE NONCLUSTERED INDEX [IX_par_Customer__DistrictId] ON [par].[Customer] ([CompanyId], [DistrictId]);
CREATE NONCLUSTERED INDEX [IX_par_Customer__UpazilaId] ON [par].[Customer] ([CompanyId], [UpazilaId]);
CREATE NONCLUSTERED INDEX [IX_par_Customer__PriceListId] ON [par].[Customer] ([CompanyId], [PriceListId]);
CREATE NONCLUSTERED INDEX [IX_par_Customer__ReceivableAccountId] ON [par].[Customer] ([CompanyId], [ReceivableAccountId]);
CREATE NONCLUSTERED INDEX [IX_par_Customer__SalesPersonEmployeeId] ON [par].[Customer] ([CompanyId], [SalesPersonEmployeeId]);
CREATE NONCLUSTERED INDEX [IX_par_Customer__TerritoryId] ON [par].[Customer] ([CompanyId], [TerritoryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_par_CustomerAddress__CompanyId_Id] ON [par].[CustomerAddress] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_par_CustomerAddress__CustomerId] ON [par].[CustomerAddress] ([CompanyId], [CustomerId]);
CREATE NONCLUSTERED INDEX [IX_par_CustomerAddress__DistrictId] ON [par].[CustomerAddress] ([CompanyId], [DistrictId]);
CREATE NONCLUSTERED INDEX [IX_par_CustomerAddress__UpazilaId] ON [par].[CustomerAddress] ([CompanyId], [UpazilaId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_par_CustomerKyc__CompanyId_Id] ON [par].[CustomerKyc] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_par_CustomerKyc__CustomerId] ON [par].[CustomerKyc] ([CompanyId], [CustomerId]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_par_CustomerKyc__NationalIdHash] ON [par].[CustomerKyc] ([CompanyId], [NationalIdHash]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_par_DealerProfile__CompanyId_Id] ON [par].[DealerProfile] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_par_DealerProfile__CustomerId] ON [par].[DealerProfile] ([CompanyId], [CustomerId]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_par_DealerProfile__TerritoryId] ON [par].[DealerProfile] ([CompanyId], [TerritoryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_par_Supplier__CompanyId_Id] ON [par].[Supplier] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_par_Supplier__Code] ON [par].[Supplier] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_par_Supplier__Name] ON [par].[Supplier] ([CompanyId], [Name]);
CREATE NONCLUSTERED INDEX [IX_par_Supplier__DistrictId] ON [par].[Supplier] ([CompanyId], [DistrictId]);
CREATE NONCLUSTERED INDEX [IX_par_Supplier__PayableAccountId] ON [par].[Supplier] ([CompanyId], [PayableAccountId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_par_SupplierProduct__CompanyId_Id] ON [par].[SupplierProduct] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_par_SupplierProduct__SupplierId_VariantId] ON [par].[SupplierProduct] ([CompanyId], [SupplierId], [VariantId]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_par_SupplierProduct__VariantId] ON [par].[SupplierProduct] ([CompanyId], [VariantId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_Department__CompanyId_Id] ON [hr].[Department] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_Department__Code] ON [hr].[Department] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_hr_Department__ParentId] ON [hr].[Department] ([CompanyId], [ParentId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_Designation__CompanyId_Id] ON [hr].[Designation] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_Designation__Code] ON [hr].[Designation] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_Employee__CompanyId_Id] ON [hr].[Employee] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_Employee__EmployeeNo] ON [hr].[Employee] ([CompanyId], [EmployeeNo]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_Employee__UserId] ON [hr].[Employee] ([CompanyId], [UserId]) WHERE [UserId] IS NOT NULL AND [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_hr_Employee__FullName] ON [hr].[Employee] ([CompanyId], [FullName]);
CREATE NONCLUSTERED INDEX [IX_hr_Employee__DepartmentId] ON [hr].[Employee] ([CompanyId], [DepartmentId]);
CREATE NONCLUSTERED INDEX [IX_hr_Employee__DesignationId] ON [hr].[Employee] ([CompanyId], [DesignationId]);
CREATE NONCLUSTERED INDEX [IX_hr_Employee__BranchId] ON [hr].[Employee] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_hr_Employee__FactoryId] ON [hr].[Employee] ([CompanyId], [FactoryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_SalaryComponent__CompanyId_Id] ON [hr].[SalaryComponent] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_SalaryComponent__Code] ON [hr].[SalaryComponent] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_hr_SalaryComponent__ExpenseAccountId] ON [hr].[SalaryComponent] ([CompanyId], [ExpenseAccountId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_EmployeeSalaryComponent__CompanyId_Id] ON [hr].[EmployeeSalaryComponent] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_EmployeeSalaryComponent__EmployeeId_SalaryComponentId_EffectiveFrom] ON [hr].[EmployeeSalaryComponent] ([CompanyId], [EmployeeId], [SalaryComponentId], [EffectiveFrom]);
CREATE NONCLUSTERED INDEX [IX_hr_EmployeeSalaryComponent__SalaryComponentId] ON [hr].[EmployeeSalaryComponent] ([CompanyId], [SalaryComponentId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_Attendance__CompanyId_Id] ON [hr].[Attendance] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_Attendance__EmployeeId_AttendanceDate] ON [hr].[Attendance] ([CompanyId], [EmployeeId], [AttendanceDate]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_LeaveType__CompanyId_Id] ON [hr].[LeaveType] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_LeaveType__Code] ON [hr].[LeaveType] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_LeaveApplication__CompanyId_Id] ON [hr].[LeaveApplication] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_hr_LeaveApplication__EmployeeId] ON [hr].[LeaveApplication] ([CompanyId], [EmployeeId]);
CREATE NONCLUSTERED INDEX [IX_hr_LeaveApplication__LeaveTypeId] ON [hr].[LeaveApplication] ([CompanyId], [LeaveTypeId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_EmployeeAdvance__CompanyId_Id] ON [hr].[EmployeeAdvance] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_hr_EmployeeAdvance__EmployeeId] ON [hr].[EmployeeAdvance] ([CompanyId], [EmployeeId]);
CREATE NONCLUSTERED INDEX [IX_hr_EmployeeAdvance__CashBankAccountId] ON [hr].[EmployeeAdvance] ([CompanyId], [CashBankAccountId]);
CREATE NONCLUSTERED INDEX [IX_hr_EmployeeAdvance__JournalEntryId] ON [hr].[EmployeeAdvance] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_PayrollRun__CompanyId_Id] ON [hr].[PayrollRun] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_PayrollRun__RunNo] ON [hr].[PayrollRun] ([CompanyId], [RunNo]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_PayrollRun__BranchId_PeriodYear_PeriodMonth] ON [hr].[PayrollRun] ([CompanyId], [BranchId], [PeriodYear], [PeriodMonth]) WHERE [IsDeleted] = 0 AND [Status] <> 'Cancelled';
CREATE NONCLUSTERED INDEX [IX_hr_PayrollRun__JournalEntryId] ON [hr].[PayrollRun] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_PayrollLine__CompanyId_Id] ON [hr].[PayrollLine] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_PayrollLine__PayrollRunId_EmployeeId] ON [hr].[PayrollLine] ([CompanyId], [PayrollRunId], [EmployeeId]);
CREATE NONCLUSTERED INDEX [IX_hr_PayrollLine__EmployeeId] ON [hr].[PayrollLine] ([CompanyId], [EmployeeId]);
CREATE NONCLUSTERED INDEX [IX_hr_PayrollLine__PaymentMethodId] ON [hr].[PayrollLine] ([CompanyId], [PaymentMethodId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_PayrollLineComponent__CompanyId_Id] ON [hr].[PayrollLineComponent] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_hr_PayrollLineComponent__PayrollLineId_SalaryComponentId] ON [hr].[PayrollLineComponent] ([CompanyId], [PayrollLineId], [SalaryComponentId]);
CREATE NONCLUSTERED INDEX [IX_hr_PayrollLineComponent__SalaryComponentId] ON [hr].[PayrollLineComponent] ([CompanyId], [SalaryComponentId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_Batch__CompanyId_Id] ON [inv].[Batch] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_Batch__VariantId_BatchNo] ON [inv].[Batch] ([CompanyId], [VariantId], [BatchNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_inv_Batch__ExpiryDate] ON [inv].[Batch] ([CompanyId], [ExpiryDate]);
CREATE NONCLUSTERED INDEX [IX_inv_Batch__SupplierId] ON [inv].[Batch] ([CompanyId], [SupplierId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_SerialNumber__CompanyId_Id] ON [inv].[SerialNumber] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_SerialNumber__VariantId_SerialNo] ON [inv].[SerialNumber] ([CompanyId], [VariantId], [SerialNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_inv_SerialNumber__CurrentWarehouseId_Status] ON [inv].[SerialNumber] ([CompanyId], [CurrentWarehouseId], [Status]);
CREATE NONCLUSTERED INDEX [IX_inv_SerialNumber__BatchId] ON [inv].[SerialNumber] ([CompanyId], [BatchId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_StockLedger__CompanyId_Id] ON [inv].[StockLedger] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_StockLedger__PostingKey] ON [inv].[StockLedger] ([CompanyId], [PostingKey]);
CREATE NONCLUSTERED INDEX [IX_inv_StockLedger__WarehouseId_VariantId_MovementDate] ON [inv].[StockLedger] ([CompanyId], [WarehouseId], [VariantId], [MovementDate]) INCLUDE ([QtyIn], [QtyOut], [CostValue]);
CREATE NONCLUSTERED INDEX [IX_inv_StockLedger__VariantId_MovementDate] ON [inv].[StockLedger] ([CompanyId], [VariantId], [MovementDate]);
CREATE NONCLUSTERED INDEX [IX_inv_StockLedger__SourceType_SourceId] ON [inv].[StockLedger] ([CompanyId], [SourceType], [SourceId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockLedger__BranchId] ON [inv].[StockLedger] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockLedger__BatchId] ON [inv].[StockLedger] ([CompanyId], [BatchId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockLedger__SerialId] ON [inv].[StockLedger] ([CompanyId], [SerialId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockLedger__EntryUnitId] ON [inv].[StockLedger] ([CompanyId], [EntryUnitId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockLedger__ReversalOfLedgerId] ON [inv].[StockLedger] ([CompanyId], [ReversalOfLedgerId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_StockBalance__CompanyId_Id] ON [inv].[StockBalance] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_StockBalance__WarehouseId_VariantId_BatchId] ON [inv].[StockBalance] ([CompanyId], [WarehouseId], [VariantId], [BatchId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockBalance__VariantId_WarehouseId] ON [inv].[StockBalance] ([CompanyId], [VariantId], [WarehouseId]) INCLUDE ([QtyOnHand]);
CREATE NONCLUSTERED INDEX [IX_inv_StockBalance__BatchId] ON [inv].[StockBalance] ([CompanyId], [BatchId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockBalance__LastLedgerId] ON [inv].[StockBalance] ([CompanyId], [LastLedgerId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_StockValuationLayer__CompanyId_Id] ON [inv].[StockValuationLayer] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_inv_StockValuationLayer__WarehouseId_VariantId_ReceivedAt] ON [inv].[StockValuationLayer] ([CompanyId], [WarehouseId], [VariantId], [ReceivedAt]) INCLUDE ([RemainingQty], [UnitCost]);
CREATE NONCLUSTERED INDEX [IX_inv_StockValuationLayer__VariantId] ON [inv].[StockValuationLayer] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockValuationLayer__BatchId] ON [inv].[StockValuationLayer] ([CompanyId], [BatchId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockValuationLayer__SourceLedgerId] ON [inv].[StockValuationLayer] ([CompanyId], [SourceLedgerId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_StockReservation__CompanyId_Id] ON [inv].[StockReservation] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_inv_StockReservation__SourceType_SourceId] ON [inv].[StockReservation] ([CompanyId], [SourceType], [SourceId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockReservation__WarehouseId_VariantId_Status] ON [inv].[StockReservation] ([CompanyId], [WarehouseId], [VariantId], [Status]);
CREATE NONCLUSTERED INDEX [IX_inv_StockReservation__VariantId] ON [inv].[StockReservation] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockReservation__BatchId] ON [inv].[StockReservation] ([CompanyId], [BatchId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_ReorderRule__CompanyId_Id] ON [inv].[ReorderRule] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_ReorderRule__VariantId_WarehouseId] ON [inv].[ReorderRule] ([CompanyId], [VariantId], [WarehouseId]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_inv_ReorderRule__WarehouseId] ON [inv].[ReorderRule] ([CompanyId], [WarehouseId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_StockTransfer__CompanyId_Id] ON [inv].[StockTransfer] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_StockTransfer__TransferNo] ON [inv].[StockTransfer] ([CompanyId], [TransferNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_inv_StockTransfer__FromWarehouseId] ON [inv].[StockTransfer] ([CompanyId], [FromWarehouseId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockTransfer__ToWarehouseId] ON [inv].[StockTransfer] ([CompanyId], [ToWarehouseId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_StockTransferLine__CompanyId_Id] ON [inv].[StockTransferLine] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_StockTransferLine__TransferId_LineNo] ON [inv].[StockTransferLine] ([CompanyId], [TransferId], [LineNo]);
CREATE NONCLUSTERED INDEX [IX_inv_StockTransferLine__VariantId] ON [inv].[StockTransferLine] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockTransferLine__BatchId] ON [inv].[StockTransferLine] ([CompanyId], [BatchId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockTransferLine__UnitId] ON [inv].[StockTransferLine] ([CompanyId], [UnitId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_StockAdjustment__CompanyId_Id] ON [inv].[StockAdjustment] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_StockAdjustment__AdjustmentNo] ON [inv].[StockAdjustment] ([CompanyId], [AdjustmentNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_inv_StockAdjustment__WarehouseId] ON [inv].[StockAdjustment] ([CompanyId], [WarehouseId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockAdjustment__JournalEntryId] ON [inv].[StockAdjustment] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_StockAdjustmentLine__CompanyId_Id] ON [inv].[StockAdjustmentLine] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_StockAdjustmentLine__AdjustmentId_LineNo] ON [inv].[StockAdjustmentLine] ([CompanyId], [AdjustmentId], [LineNo]);
CREATE NONCLUSTERED INDEX [IX_inv_StockAdjustmentLine__VariantId] ON [inv].[StockAdjustmentLine] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockAdjustmentLine__BatchId] ON [inv].[StockAdjustmentLine] ([CompanyId], [BatchId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_LineSerial__CompanyId_Id] ON [inv].[LineSerial] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_LineSerial__SourceType_SourceLineId_SerialId] ON [inv].[LineSerial] ([CompanyId], [SourceType], [SourceLineId], [SerialId]);
CREATE NONCLUSTERED INDEX [IX_inv_LineSerial__SerialId] ON [inv].[LineSerial] ([CompanyId], [SerialId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_StockPeriodSnapshot__CompanyId_Id] ON [inv].[StockPeriodSnapshot] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_inv_StockPeriodSnapshot__FiscalPeriodId_WarehouseId_VariantId] ON [inv].[StockPeriodSnapshot] ([CompanyId], [FiscalPeriodId], [WarehouseId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockPeriodSnapshot__WarehouseId] ON [inv].[StockPeriodSnapshot] ([CompanyId], [WarehouseId]);
CREATE NONCLUSTERED INDEX [IX_inv_StockPeriodSnapshot__VariantId] ON [inv].[StockPeriodSnapshot] ([CompanyId], [VariantId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_proj_Project__CompanyId_Id] ON [proj].[Project] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_proj_Project__ProjectNo] ON [proj].[Project] ([CompanyId], [ProjectNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_proj_Project__CustomerId] ON [proj].[Project] ([CompanyId], [CustomerId]);
CREATE NONCLUSTERED INDEX [IX_proj_Project__BranchId] ON [proj].[Project] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_proj_Project__ProjectManagerEmployeeId] ON [proj].[Project] ([CompanyId], [ProjectManagerEmployeeId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_proj_ProjectMilestone__CompanyId_Id] ON [proj].[ProjectMilestone] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_proj_ProjectMilestone__ProjectId_Seq] ON [proj].[ProjectMilestone] ([CompanyId], [ProjectId], [Seq]);
CREATE NONCLUSTERED INDEX [IX_proj_ProjectMilestone__SalesInvoiceId] ON [proj].[ProjectMilestone] ([CompanyId], [SalesInvoiceId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cus_CustomOrder__CompanyId_Id] ON [cus].[CustomOrder] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cus_CustomOrder__OrderNo] ON [cus].[CustomOrder] ([CompanyId], [OrderNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_cus_CustomOrder__BranchId] ON [cus].[CustomOrder] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_cus_CustomOrder__CustomerId] ON [cus].[CustomOrder] ([CompanyId], [CustomerId]);
CREATE NONCLUSTERED INDEX [IX_cus_CustomOrder__ProjectId] ON [cus].[CustomOrder] ([CompanyId], [ProjectId]);
CREATE NONCLUSTERED INDEX [IX_cus_CustomOrder__QuotationId] ON [cus].[CustomOrder] ([CompanyId], [QuotationId]);
CREATE NONCLUSTERED INDEX [IX_cus_CustomOrder__DesignerEmployeeId] ON [cus].[CustomOrder] ([CompanyId], [DesignerEmployeeId]);
CREATE NONCLUSTERED INDEX [IX_cus_CustomOrder__SalesPersonEmployeeId] ON [cus].[CustomOrder] ([CompanyId], [SalesPersonEmployeeId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cus_CustomOrderItem__CompanyId_Id] ON [cus].[CustomOrderItem] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cus_CustomOrderItem__CustomOrderId_LineNo] ON [cus].[CustomOrderItem] ([CompanyId], [CustomOrderId], [LineNo]);
CREATE NONCLUSTERED INDEX [IX_cus_CustomOrderItem__VariantId] ON [cus].[CustomOrderItem] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_cus_CustomOrderItem__BomId] ON [cus].[CustomOrderItem] ([CompanyId], [BomId]);
CREATE NONCLUSTERED INDEX [IX_cus_CustomOrderItem__UnitId] ON [cus].[CustomOrderItem] ([CompanyId], [UnitId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_cus_CustomOrderStatusHistory__CompanyId_Id] ON [cus].[CustomOrderStatusHistory] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_cus_CustomOrderStatusHistory__CustomOrderId_CreatedAt] ON [cus].[CustomOrderStatusHistory] ([CompanyId], [CustomOrderId], [CreatedAt]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pos_Counter__CompanyId_Id] ON [pos].[Counter] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pos_Counter__Code] ON [pos].[Counter] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_pos_Counter__BranchId] ON [pos].[Counter] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_pos_Counter__WarehouseId] ON [pos].[Counter] ([CompanyId], [WarehouseId]);
CREATE NONCLUSTERED INDEX [IX_pos_Counter__DefaultCashBankAccountId] ON [pos].[Counter] ([CompanyId], [DefaultCashBankAccountId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pos_CashRegisterSession__CompanyId_Id] ON [pos].[CashRegisterSession] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pos_CashRegisterSession__SessionNo] ON [pos].[CashRegisterSession] ([CompanyId], [SessionNo]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_pos_CashRegisterSession__CounterId] ON [pos].[CashRegisterSession] ([CompanyId], [CounterId]) WHERE [IsDeleted] = 0 AND [Status] = 'Open';
CREATE UNIQUE NONCLUSTERED INDEX [UX_pos_CashMovement__CompanyId_Id] ON [pos].[CashMovement] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_pos_CashMovement__SessionId] ON [pos].[CashMovement] ([CompanyId], [SessionId]);
CREATE NONCLUSTERED INDEX [IX_pos_CashMovement__JournalEntryId] ON [pos].[CashMovement] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_Quotation__CompanyId_Id] ON [sal].[Quotation] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_Quotation__QuotationNo] ON [sal].[Quotation] ([CompanyId], [QuotationNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_sal_Quotation__BranchId] ON [sal].[Quotation] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_sal_Quotation__CustomerId] ON [sal].[Quotation] ([CompanyId], [CustomerId]);
CREATE NONCLUSTERED INDEX [IX_sal_Quotation__PriceListId] ON [sal].[Quotation] ([CompanyId], [PriceListId]);
CREATE NONCLUSTERED INDEX [IX_sal_Quotation__SalesPersonEmployeeId] ON [sal].[Quotation] ([CompanyId], [SalesPersonEmployeeId]);
CREATE NONCLUSTERED INDEX [IX_sal_Quotation__ProjectId] ON [sal].[Quotation] ([CompanyId], [ProjectId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_QuotationLine__CompanyId_Id] ON [sal].[QuotationLine] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_QuotationLine__QuotationId_LineNo] ON [sal].[QuotationLine] ([CompanyId], [QuotationId], [LineNo]);
CREATE NONCLUSTERED INDEX [IX_sal_QuotationLine__VariantId] ON [sal].[QuotationLine] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_sal_QuotationLine__UnitId] ON [sal].[QuotationLine] ([CompanyId], [UnitId]);
CREATE NONCLUSTERED INDEX [IX_sal_QuotationLine__TaxRateId] ON [sal].[QuotationLine] ([CompanyId], [TaxRateId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_SalesOrder__CompanyId_Id] ON [sal].[SalesOrder] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_SalesOrder__OrderNo] ON [sal].[SalesOrder] ([CompanyId], [OrderNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_sal_SalesOrder__BranchId] ON [sal].[SalesOrder] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesOrder__CustomerId] ON [sal].[SalesOrder] ([CompanyId], [CustomerId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesOrder__WarehouseId] ON [sal].[SalesOrder] ([CompanyId], [WarehouseId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesOrder__QuotationId] ON [sal].[SalesOrder] ([CompanyId], [QuotationId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesOrder__CustomOrderId] ON [sal].[SalesOrder] ([CompanyId], [CustomOrderId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesOrder__ProjectId] ON [sal].[SalesOrder] ([CompanyId], [ProjectId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesOrder__SalesPersonEmployeeId] ON [sal].[SalesOrder] ([CompanyId], [SalesPersonEmployeeId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesOrder__DeliveryAddressId] ON [sal].[SalesOrder] ([CompanyId], [DeliveryAddressId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_SalesOrderLine__CompanyId_Id] ON [sal].[SalesOrderLine] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_SalesOrderLine__SalesOrderId_LineNo] ON [sal].[SalesOrderLine] ([CompanyId], [SalesOrderId], [LineNo]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesOrderLine__VariantId] ON [sal].[SalesOrderLine] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesOrderLine__UnitId] ON [sal].[SalesOrderLine] ([CompanyId], [UnitId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesOrderLine__TaxRateId] ON [sal].[SalesOrderLine] ([CompanyId], [TaxRateId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_SalesInvoice__CompanyId_Id] ON [sal].[SalesInvoice] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_SalesInvoice__InvoiceNo] ON [sal].[SalesInvoice] ([CompanyId], [InvoiceNo]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_SalesInvoice__IdempotencyKey] ON [sal].[SalesInvoice] ([CompanyId], [IdempotencyKey]) WHERE [IdempotencyKey] IS NOT NULL AND [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_sal_SalesInvoice__CustomerId_InvoiceDate] ON [sal].[SalesInvoice] ([CompanyId], [CustomerId], [InvoiceDate]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesInvoice__BranchId_InvoiceDate] ON [sal].[SalesInvoice] ([CompanyId], [BranchId], [InvoiceDate]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesInvoice__Status_DueDate] ON [sal].[SalesInvoice] ([CompanyId], [Status], [DueDate]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesInvoice__WarehouseId] ON [sal].[SalesInvoice] ([CompanyId], [WarehouseId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesInvoice__SalesOrderId] ON [sal].[SalesInvoice] ([CompanyId], [SalesOrderId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesInvoice__ProjectId] ON [sal].[SalesInvoice] ([CompanyId], [ProjectId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesInvoice__PosSessionId] ON [sal].[SalesInvoice] ([CompanyId], [PosSessionId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesInvoice__SalesPersonEmployeeId] ON [sal].[SalesInvoice] ([CompanyId], [SalesPersonEmployeeId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesInvoice__CurrencyId] ON [sal].[SalesInvoice] ([CompanyId], [CurrencyId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesInvoice__JournalEntryId] ON [sal].[SalesInvoice] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_SalesInvoiceLine__CompanyId_Id] ON [sal].[SalesInvoiceLine] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_SalesInvoiceLine__SalesInvoiceId_LineNo] ON [sal].[SalesInvoiceLine] ([CompanyId], [SalesInvoiceId], [LineNo]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesInvoiceLine__VariantId] ON [sal].[SalesInvoiceLine] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesInvoiceLine__UnitId] ON [sal].[SalesInvoiceLine] ([CompanyId], [UnitId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesInvoiceLine__TaxRateId] ON [sal].[SalesInvoiceLine] ([CompanyId], [TaxRateId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesInvoiceLine__SalesOrderLineId] ON [sal].[SalesInvoiceLine] ([CompanyId], [SalesOrderLineId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesInvoiceLine__BatchId] ON [sal].[SalesInvoiceLine] ([CompanyId], [BatchId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_SalesReturn__CompanyId_Id] ON [sal].[SalesReturn] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_SalesReturn__ReturnNo] ON [sal].[SalesReturn] ([CompanyId], [ReturnNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_sal_SalesReturn__BranchId] ON [sal].[SalesReturn] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesReturn__WarehouseId] ON [sal].[SalesReturn] ([CompanyId], [WarehouseId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesReturn__CustomerId] ON [sal].[SalesReturn] ([CompanyId], [CustomerId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesReturn__SalesInvoiceId] ON [sal].[SalesReturn] ([CompanyId], [SalesInvoiceId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesReturn__RefundPaymentMethodId] ON [sal].[SalesReturn] ([CompanyId], [RefundPaymentMethodId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesReturn__RefundCashBankAccountId] ON [sal].[SalesReturn] ([CompanyId], [RefundCashBankAccountId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesReturn__JournalEntryId] ON [sal].[SalesReturn] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_SalesReturnLine__CompanyId_Id] ON [sal].[SalesReturnLine] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_SalesReturnLine__SalesReturnId_LineNo] ON [sal].[SalesReturnLine] ([CompanyId], [SalesReturnId], [LineNo]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesReturnLine__VariantId] ON [sal].[SalesReturnLine] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesReturnLine__UnitId] ON [sal].[SalesReturnLine] ([CompanyId], [UnitId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesReturnLine__TaxRateId] ON [sal].[SalesReturnLine] ([CompanyId], [TaxRateId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesReturnLine__SalesInvoiceLineId] ON [sal].[SalesReturnLine] ([CompanyId], [SalesInvoiceLineId]);
CREATE NONCLUSTERED INDEX [IX_sal_SalesReturnLine__BatchId] ON [sal].[SalesReturnLine] ([CompanyId], [BatchId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_Vehicle__CompanyId_Id] ON [sal].[Vehicle] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_Vehicle__RegistrationNo] ON [sal].[Vehicle] ([CompanyId], [RegistrationNo]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_DeliveryOrder__CompanyId_Id] ON [sal].[DeliveryOrder] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_DeliveryOrder__DeliveryNo] ON [sal].[DeliveryOrder] ([CompanyId], [DeliveryNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_sal_DeliveryOrder__Status_ScheduledDate] ON [sal].[DeliveryOrder] ([CompanyId], [Status], [ScheduledDate]);
CREATE NONCLUSTERED INDEX [IX_sal_DeliveryOrder__BranchId] ON [sal].[DeliveryOrder] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_sal_DeliveryOrder__WarehouseId] ON [sal].[DeliveryOrder] ([CompanyId], [WarehouseId]);
CREATE NONCLUSTERED INDEX [IX_sal_DeliveryOrder__SalesOrderId] ON [sal].[DeliveryOrder] ([CompanyId], [SalesOrderId]);
CREATE NONCLUSTERED INDEX [IX_sal_DeliveryOrder__SalesInvoiceId] ON [sal].[DeliveryOrder] ([CompanyId], [SalesInvoiceId]);
CREATE NONCLUSTERED INDEX [IX_sal_DeliveryOrder__CustomerId] ON [sal].[DeliveryOrder] ([CompanyId], [CustomerId]);
CREATE NONCLUSTERED INDEX [IX_sal_DeliveryOrder__DeliveryAddressId] ON [sal].[DeliveryOrder] ([CompanyId], [DeliveryAddressId]);
CREATE NONCLUSTERED INDEX [IX_sal_DeliveryOrder__VehicleId] ON [sal].[DeliveryOrder] ([CompanyId], [VehicleId]);
CREATE NONCLUSTERED INDEX [IX_sal_DeliveryOrder__DriverEmployeeId] ON [sal].[DeliveryOrder] ([CompanyId], [DriverEmployeeId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_DeliveryOrderLine__CompanyId_Id] ON [sal].[DeliveryOrderLine] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_DeliveryOrderLine__DeliveryOrderId_LineNo] ON [sal].[DeliveryOrderLine] ([CompanyId], [DeliveryOrderId], [LineNo]);
CREATE NONCLUSTERED INDEX [IX_sal_DeliveryOrderLine__SalesOrderLineId] ON [sal].[DeliveryOrderLine] ([CompanyId], [SalesOrderLineId]);
CREATE NONCLUSTERED INDEX [IX_sal_DeliveryOrderLine__SalesInvoiceLineId] ON [sal].[DeliveryOrderLine] ([CompanyId], [SalesInvoiceLineId]);
CREATE NONCLUSTERED INDEX [IX_sal_DeliveryOrderLine__VariantId] ON [sal].[DeliveryOrderLine] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_sal_DeliveryOrderLine__UnitId] ON [sal].[DeliveryOrderLine] ([CompanyId], [UnitId]);
CREATE NONCLUSTERED INDEX [IX_sal_DeliveryOrderLine__BatchId] ON [sal].[DeliveryOrderLine] ([CompanyId], [BatchId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_CommissionRule__CompanyId_Id] ON [sal].[CommissionRule] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_sal_CommissionRule__CategoryId] ON [sal].[CommissionRule] ([CompanyId], [CategoryId]);
CREATE NONCLUSTERED INDEX [IX_sal_CommissionRule__EmployeeId] ON [sal].[CommissionRule] ([CompanyId], [EmployeeId]);
CREATE NONCLUSTERED INDEX [IX_sal_CommissionRule__CustomerId] ON [sal].[CommissionRule] ([CompanyId], [CustomerId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_CommissionEntry__CompanyId_Id] ON [sal].[CommissionEntry] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sal_CommissionEntry__SalesInvoiceId_RuleId_EmployeeId_CustomerId] ON [sal].[CommissionEntry] ([CompanyId], [SalesInvoiceId], [RuleId], [EmployeeId], [CustomerId]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_sal_CommissionEntry__RuleId] ON [sal].[CommissionEntry] ([CompanyId], [RuleId]);
CREATE NONCLUSTERED INDEX [IX_sal_CommissionEntry__EmployeeId] ON [sal].[CommissionEntry] ([CompanyId], [EmployeeId]);
CREATE NONCLUSTERED INDEX [IX_sal_CommissionEntry__CustomerId] ON [sal].[CommissionEntry] ([CompanyId], [CustomerId]);
CREATE NONCLUSTERED INDEX [IX_sal_CommissionEntry__PayrollLineId] ON [sal].[CommissionEntry] ([CompanyId], [PayrollLineId]);
CREATE NONCLUSTERED INDEX [IX_sal_CommissionEntry__JournalEntryId] ON [sal].[CommissionEntry] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pay_CustomerReceipt__CompanyId_Id] ON [pay].[CustomerReceipt] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pay_CustomerReceipt__ReceiptNo] ON [pay].[CustomerReceipt] ([CompanyId], [ReceiptNo]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_pay_CustomerReceipt__IdempotencyKey] ON [pay].[CustomerReceipt] ([CompanyId], [IdempotencyKey]) WHERE [IdempotencyKey] IS NOT NULL AND [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_pay_CustomerReceipt__CustomerId_ReceiptDate] ON [pay].[CustomerReceipt] ([CompanyId], [CustomerId], [ReceiptDate]);
CREATE NONCLUSTERED INDEX [IX_pay_CustomerReceipt__BranchId] ON [pay].[CustomerReceipt] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_pay_CustomerReceipt__PaymentMethodId] ON [pay].[CustomerReceipt] ([CompanyId], [PaymentMethodId]);
CREATE NONCLUSTERED INDEX [IX_pay_CustomerReceipt__CashBankAccountId] ON [pay].[CustomerReceipt] ([CompanyId], [CashBankAccountId]);
CREATE NONCLUSTERED INDEX [IX_pay_CustomerReceipt__PosSessionId] ON [pay].[CustomerReceipt] ([CompanyId], [PosSessionId]);
CREATE NONCLUSTERED INDEX [IX_pay_CustomerReceipt__JournalEntryId] ON [pay].[CustomerReceipt] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pay_CustomerReceiptAllocation__CompanyId_Id] ON [pay].[CustomerReceiptAllocation] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_pay_CustomerReceiptAllocation__SalesInvoiceId] ON [pay].[CustomerReceiptAllocation] ([CompanyId], [SalesInvoiceId]);
CREATE NONCLUSTERED INDEX [IX_pay_CustomerReceiptAllocation__SalesOrderId] ON [pay].[CustomerReceiptAllocation] ([CompanyId], [SalesOrderId]);
CREATE NONCLUSTERED INDEX [IX_pay_CustomerReceiptAllocation__ReceiptId] ON [pay].[CustomerReceiptAllocation] ([CompanyId], [ReceiptId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pay_SupplierPayment__CompanyId_Id] ON [pay].[SupplierPayment] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pay_SupplierPayment__PaymentNo] ON [pay].[SupplierPayment] ([CompanyId], [PaymentNo]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_pay_SupplierPayment__IdempotencyKey] ON [pay].[SupplierPayment] ([CompanyId], [IdempotencyKey]) WHERE [IdempotencyKey] IS NOT NULL AND [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_pay_SupplierPayment__SupplierId_PaymentDate] ON [pay].[SupplierPayment] ([CompanyId], [SupplierId], [PaymentDate]);
CREATE NONCLUSTERED INDEX [IX_pay_SupplierPayment__BranchId] ON [pay].[SupplierPayment] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_pay_SupplierPayment__PaymentMethodId] ON [pay].[SupplierPayment] ([CompanyId], [PaymentMethodId]);
CREATE NONCLUSTERED INDEX [IX_pay_SupplierPayment__CashBankAccountId] ON [pay].[SupplierPayment] ([CompanyId], [CashBankAccountId]);
CREATE NONCLUSTERED INDEX [IX_pay_SupplierPayment__JournalEntryId] ON [pay].[SupplierPayment] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_PurchaseOrder__CompanyId_Id] ON [pur].[PurchaseOrder] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_PurchaseOrder__PoNo] ON [pur].[PurchaseOrder] ([CompanyId], [PoNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseOrder__SupplierId_OrderDate] ON [pur].[PurchaseOrder] ([CompanyId], [SupplierId], [OrderDate]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseOrder__BranchId] ON [pur].[PurchaseOrder] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseOrder__WarehouseId] ON [pur].[PurchaseOrder] ([CompanyId], [WarehouseId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseOrder__CurrencyId] ON [pur].[PurchaseOrder] ([CompanyId], [CurrencyId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_PurchaseOrderLine__CompanyId_Id] ON [pur].[PurchaseOrderLine] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_PurchaseOrderLine__PurchaseOrderId_LineNo] ON [pur].[PurchaseOrderLine] ([CompanyId], [PurchaseOrderId], [LineNo]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseOrderLine__VariantId] ON [pur].[PurchaseOrderLine] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseOrderLine__UnitId] ON [pur].[PurchaseOrderLine] ([CompanyId], [UnitId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseOrderLine__TaxRateId] ON [pur].[PurchaseOrderLine] ([CompanyId], [TaxRateId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_GoodsReceipt__CompanyId_Id] ON [pur].[GoodsReceipt] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_GoodsReceipt__GrnNo] ON [pur].[GoodsReceipt] ([CompanyId], [GrnNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_pur_GoodsReceipt__SupplierId_ReceiptDate] ON [pur].[GoodsReceipt] ([CompanyId], [SupplierId], [ReceiptDate]);
CREATE NONCLUSTERED INDEX [IX_pur_GoodsReceipt__BranchId] ON [pur].[GoodsReceipt] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_pur_GoodsReceipt__WarehouseId] ON [pur].[GoodsReceipt] ([CompanyId], [WarehouseId]);
CREATE NONCLUSTERED INDEX [IX_pur_GoodsReceipt__PurchaseOrderId] ON [pur].[GoodsReceipt] ([CompanyId], [PurchaseOrderId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_GoodsReceiptLine__CompanyId_Id] ON [pur].[GoodsReceiptLine] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_GoodsReceiptLine__GoodsReceiptId_LineNo] ON [pur].[GoodsReceiptLine] ([CompanyId], [GoodsReceiptId], [LineNo]);
CREATE NONCLUSTERED INDEX [IX_pur_GoodsReceiptLine__VariantId] ON [pur].[GoodsReceiptLine] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_pur_GoodsReceiptLine__UnitId] ON [pur].[GoodsReceiptLine] ([CompanyId], [UnitId]);
CREATE NONCLUSTERED INDEX [IX_pur_GoodsReceiptLine__TaxRateId] ON [pur].[GoodsReceiptLine] ([CompanyId], [TaxRateId]);
CREATE NONCLUSTERED INDEX [IX_pur_GoodsReceiptLine__PurchaseOrderLineId] ON [pur].[GoodsReceiptLine] ([CompanyId], [PurchaseOrderLineId]);
CREATE NONCLUSTERED INDEX [IX_pur_GoodsReceiptLine__BatchId] ON [pur].[GoodsReceiptLine] ([CompanyId], [BatchId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_PurchaseInvoice__CompanyId_Id] ON [pur].[PurchaseInvoice] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_PurchaseInvoice__InvoiceNo] ON [pur].[PurchaseInvoice] ([CompanyId], [InvoiceNo]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_PurchaseInvoice__SupplierId_SupplierInvoiceNo] ON [pur].[PurchaseInvoice] ([CompanyId], [SupplierId], [SupplierInvoiceNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseInvoice__SupplierId_InvoiceDate] ON [pur].[PurchaseInvoice] ([CompanyId], [SupplierId], [InvoiceDate]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseInvoice__Status_DueDate] ON [pur].[PurchaseInvoice] ([CompanyId], [Status], [DueDate]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseInvoice__BranchId] ON [pur].[PurchaseInvoice] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseInvoice__WarehouseId] ON [pur].[PurchaseInvoice] ([CompanyId], [WarehouseId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseInvoice__PurchaseOrderId] ON [pur].[PurchaseInvoice] ([CompanyId], [PurchaseOrderId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseInvoice__GoodsReceiptId] ON [pur].[PurchaseInvoice] ([CompanyId], [GoodsReceiptId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseInvoice__CurrencyId] ON [pur].[PurchaseInvoice] ([CompanyId], [CurrencyId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseInvoice__JournalEntryId] ON [pur].[PurchaseInvoice] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_PurchaseInvoiceLine__CompanyId_Id] ON [pur].[PurchaseInvoiceLine] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_PurchaseInvoiceLine__PurchaseInvoiceId_LineNo] ON [pur].[PurchaseInvoiceLine] ([CompanyId], [PurchaseInvoiceId], [LineNo]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseInvoiceLine__VariantId] ON [pur].[PurchaseInvoiceLine] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseInvoiceLine__UnitId] ON [pur].[PurchaseInvoiceLine] ([CompanyId], [UnitId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseInvoiceLine__TaxRateId] ON [pur].[PurchaseInvoiceLine] ([CompanyId], [TaxRateId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseInvoiceLine__GoodsReceiptLineId] ON [pur].[PurchaseInvoiceLine] ([CompanyId], [GoodsReceiptLineId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseInvoiceLine__PurchaseOrderLineId] ON [pur].[PurchaseInvoiceLine] ([CompanyId], [PurchaseOrderLineId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseInvoiceLine__BatchId] ON [pur].[PurchaseInvoiceLine] ([CompanyId], [BatchId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_PurchaseReturn__CompanyId_Id] ON [pur].[PurchaseReturn] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_PurchaseReturn__ReturnNo] ON [pur].[PurchaseReturn] ([CompanyId], [ReturnNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseReturn__BranchId] ON [pur].[PurchaseReturn] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseReturn__SupplierId] ON [pur].[PurchaseReturn] ([CompanyId], [SupplierId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseReturn__WarehouseId] ON [pur].[PurchaseReturn] ([CompanyId], [WarehouseId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseReturn__PurchaseInvoiceId] ON [pur].[PurchaseReturn] ([CompanyId], [PurchaseInvoiceId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseReturn__JournalEntryId] ON [pur].[PurchaseReturn] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_PurchaseReturnLine__CompanyId_Id] ON [pur].[PurchaseReturnLine] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pur_PurchaseReturnLine__PurchaseReturnId_LineNo] ON [pur].[PurchaseReturnLine] ([CompanyId], [PurchaseReturnId], [LineNo]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseReturnLine__VariantId] ON [pur].[PurchaseReturnLine] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseReturnLine__UnitId] ON [pur].[PurchaseReturnLine] ([CompanyId], [UnitId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseReturnLine__TaxRateId] ON [pur].[PurchaseReturnLine] ([CompanyId], [TaxRateId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseReturnLine__PurchaseInvoiceLineId] ON [pur].[PurchaseReturnLine] ([CompanyId], [PurchaseInvoiceLineId]);
CREATE NONCLUSTERED INDEX [IX_pur_PurchaseReturnLine__BatchId] ON [pur].[PurchaseReturnLine] ([CompanyId], [BatchId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_pay_SupplierPaymentAllocation__CompanyId_Id] ON [pay].[SupplierPaymentAllocation] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_pay_SupplierPaymentAllocation__PurchaseInvoiceId] ON [pay].[SupplierPaymentAllocation] ([CompanyId], [PurchaseInvoiceId]);
CREATE NONCLUSTERED INDEX [IX_pay_SupplierPaymentAllocation__PaymentId] ON [pay].[SupplierPaymentAllocation] ([CompanyId], [PaymentId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_exp_ExpenseCategory__CompanyId_Id] ON [exp].[ExpenseCategory] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_exp_ExpenseCategory__Code] ON [exp].[ExpenseCategory] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_exp_ExpenseCategory__ExpenseAccountId] ON [exp].[ExpenseCategory] ([CompanyId], [ExpenseAccountId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_exp_Expense__CompanyId_Id] ON [exp].[Expense] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_exp_Expense__ExpenseNo] ON [exp].[Expense] ([CompanyId], [ExpenseNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_exp_Expense__ExpenseDate] ON [exp].[Expense] ([CompanyId], [ExpenseDate]);
CREATE NONCLUSTERED INDEX [IX_exp_Expense__BranchId] ON [exp].[Expense] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_exp_Expense__FactoryId] ON [exp].[Expense] ([CompanyId], [FactoryId]);
CREATE NONCLUSTERED INDEX [IX_exp_Expense__ExpenseCategoryId] ON [exp].[Expense] ([CompanyId], [ExpenseCategoryId]);
CREATE NONCLUSTERED INDEX [IX_exp_Expense__SupplierId] ON [exp].[Expense] ([CompanyId], [SupplierId]);
CREATE NONCLUSTERED INDEX [IX_exp_Expense__PaymentMethodId] ON [exp].[Expense] ([CompanyId], [PaymentMethodId]);
CREATE NONCLUSTERED INDEX [IX_exp_Expense__CashBankAccountId] ON [exp].[Expense] ([CompanyId], [CashBankAccountId]);
CREATE NONCLUSTERED INDEX [IX_exp_Expense__CostCenterId] ON [exp].[Expense] ([CompanyId], [CostCenterId]);
CREATE NONCLUSTERED INDEX [IX_exp_Expense__ProjectId] ON [exp].[Expense] ([CompanyId], [ProjectId]);
CREATE NONCLUSTERED INDEX [IX_exp_Expense__JournalEntryId] ON [exp].[Expense] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_exp_IncomeCategory__CompanyId_Id] ON [exp].[IncomeCategory] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_exp_IncomeCategory__Code] ON [exp].[IncomeCategory] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_exp_IncomeCategory__IncomeAccountId] ON [exp].[IncomeCategory] ([CompanyId], [IncomeAccountId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_exp_IncomeEntry__CompanyId_Id] ON [exp].[IncomeEntry] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_exp_IncomeEntry__IncomeNo] ON [exp].[IncomeEntry] ([CompanyId], [IncomeNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_exp_IncomeEntry__BranchId] ON [exp].[IncomeEntry] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_exp_IncomeEntry__IncomeCategoryId] ON [exp].[IncomeEntry] ([CompanyId], [IncomeCategoryId]);
CREATE NONCLUSTERED INDEX [IX_exp_IncomeEntry__PaymentMethodId] ON [exp].[IncomeEntry] ([CompanyId], [PaymentMethodId]);
CREATE NONCLUSTERED INDEX [IX_exp_IncomeEntry__CashBankAccountId] ON [exp].[IncomeEntry] ([CompanyId], [CashBankAccountId]);
CREATE NONCLUSTERED INDEX [IX_exp_IncomeEntry__ProjectId] ON [exp].[IncomeEntry] ([CompanyId], [ProjectId]);
CREATE NONCLUSTERED INDEX [IX_exp_IncomeEntry__JournalEntryId] ON [exp].[IncomeEntry] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_WorkCenter__CompanyId_Id] ON [mfg].[WorkCenter] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_WorkCenter__Code] ON [mfg].[WorkCenter] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_mfg_WorkCenter__FactoryId] ON [mfg].[WorkCenter] ([CompanyId], [FactoryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_Operation__CompanyId_Id] ON [mfg].[Operation] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_Operation__Code] ON [mfg].[Operation] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_mfg_Operation__DefaultWorkCenterId] ON [mfg].[Operation] ([CompanyId], [DefaultWorkCenterId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_Bom__CompanyId_Id] ON [mfg].[Bom] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_Bom__Code] ON [mfg].[Bom] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_Bom__VariantId_VersionNo] ON [mfg].[Bom] ([CompanyId], [VariantId], [VersionNo]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_Bom__VariantId] ON [mfg].[Bom] ([CompanyId], [VariantId]) WHERE [IsDeleted] = 0 AND [IsDefault] = 1 AND [Status] = 'Active';
CREATE NONCLUSTERED INDEX [IX_mfg_Bom__UnitId] ON [mfg].[Bom] ([CompanyId], [UnitId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_BomLine__CompanyId_Id] ON [mfg].[BomLine] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_BomLine__BomId_LineNo] ON [mfg].[BomLine] ([CompanyId], [BomId], [LineNo]);
CREATE NONCLUSTERED INDEX [IX_mfg_BomLine__ComponentVariantId] ON [mfg].[BomLine] ([CompanyId], [ComponentVariantId]);
CREATE NONCLUSTERED INDEX [IX_mfg_BomLine__UnitId] ON [mfg].[BomLine] ([CompanyId], [UnitId]);
CREATE NONCLUSTERED INDEX [IX_mfg_BomLine__SubBomId] ON [mfg].[BomLine] ([CompanyId], [SubBomId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_BomOperation__CompanyId_Id] ON [mfg].[BomOperation] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_BomOperation__BomId_Sequence] ON [mfg].[BomOperation] ([CompanyId], [BomId], [Sequence]);
CREATE NONCLUSTERED INDEX [IX_mfg_BomOperation__OperationId] ON [mfg].[BomOperation] ([CompanyId], [OperationId]);
CREATE NONCLUSTERED INDEX [IX_mfg_BomOperation__WorkCenterId] ON [mfg].[BomOperation] ([CompanyId], [WorkCenterId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_ProductionPlan__CompanyId_Id] ON [mfg].[ProductionPlan] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_ProductionPlan__PlanNo] ON [mfg].[ProductionPlan] ([CompanyId], [PlanNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionPlan__FactoryId] ON [mfg].[ProductionPlan] ([CompanyId], [FactoryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_ProductionPlanLine__CompanyId_Id] ON [mfg].[ProductionPlanLine] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_ProductionPlanLine__PlanId_LineNo] ON [mfg].[ProductionPlanLine] ([CompanyId], [PlanId], [LineNo]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionPlanLine__VariantId] ON [mfg].[ProductionPlanLine] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionPlanLine__BomId] ON [mfg].[ProductionPlanLine] ([CompanyId], [BomId]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionPlanLine__UnitId] ON [mfg].[ProductionPlanLine] ([CompanyId], [UnitId]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionPlanLine__SalesOrderId] ON [mfg].[ProductionPlanLine] ([CompanyId], [SalesOrderId]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionPlanLine__CustomOrderItemId] ON [mfg].[ProductionPlanLine] ([CompanyId], [CustomOrderItemId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_ProductionOrder__CompanyId_Id] ON [mfg].[ProductionOrder] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_ProductionOrder__OrderNo] ON [mfg].[ProductionOrder] ([CompanyId], [OrderNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionOrder__FactoryId_Status] ON [mfg].[ProductionOrder] ([CompanyId], [FactoryId], [Status]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionOrder__SalesOrderId] ON [mfg].[ProductionOrder] ([CompanyId], [SalesOrderId]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionOrder__VariantId] ON [mfg].[ProductionOrder] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionOrder__BomId] ON [mfg].[ProductionOrder] ([CompanyId], [BomId]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionOrder__PlanId] ON [mfg].[ProductionOrder] ([CompanyId], [PlanId]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionOrder__CustomOrderItemId] ON [mfg].[ProductionOrder] ([CompanyId], [CustomOrderItemId]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionOrder__ProjectId] ON [mfg].[ProductionOrder] ([CompanyId], [ProjectId]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionOrder__UnitId] ON [mfg].[ProductionOrder] ([CompanyId], [UnitId]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionOrder__MaterialWarehouseId] ON [mfg].[ProductionOrder] ([CompanyId], [MaterialWarehouseId]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionOrder__OutputWarehouseId] ON [mfg].[ProductionOrder] ([CompanyId], [OutputWarehouseId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_ProductionOrderMaterial__CompanyId_Id] ON [mfg].[ProductionOrderMaterial] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_ProductionOrderMaterial__ProductionOrderId_LineNo] ON [mfg].[ProductionOrderMaterial] ([CompanyId], [ProductionOrderId], [LineNo]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionOrderMaterial__ComponentVariantId] ON [mfg].[ProductionOrderMaterial] ([CompanyId], [ComponentVariantId]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionOrderMaterial__UnitId] ON [mfg].[ProductionOrderMaterial] ([CompanyId], [UnitId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_MaterialIssue__CompanyId_Id] ON [mfg].[MaterialIssue] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_MaterialIssue__IssueNo] ON [mfg].[MaterialIssue] ([CompanyId], [IssueNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_mfg_MaterialIssue__ProductionOrderId] ON [mfg].[MaterialIssue] ([CompanyId], [ProductionOrderId]);
CREATE NONCLUSTERED INDEX [IX_mfg_MaterialIssue__WarehouseId] ON [mfg].[MaterialIssue] ([CompanyId], [WarehouseId]);
CREATE NONCLUSTERED INDEX [IX_mfg_MaterialIssue__JournalEntryId] ON [mfg].[MaterialIssue] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_MaterialIssueLine__CompanyId_Id] ON [mfg].[MaterialIssueLine] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_mfg_MaterialIssueLine__MaterialIssueId] ON [mfg].[MaterialIssueLine] ([CompanyId], [MaterialIssueId]);
CREATE NONCLUSTERED INDEX [IX_mfg_MaterialIssueLine__ProductionOrderMaterialId] ON [mfg].[MaterialIssueLine] ([CompanyId], [ProductionOrderMaterialId]);
CREATE NONCLUSTERED INDEX [IX_mfg_MaterialIssueLine__VariantId] ON [mfg].[MaterialIssueLine] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_mfg_MaterialIssueLine__BatchId] ON [mfg].[MaterialIssueLine] ([CompanyId], [BatchId]);
CREATE NONCLUSTERED INDEX [IX_mfg_MaterialIssueLine__UnitId] ON [mfg].[MaterialIssueLine] ([CompanyId], [UnitId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_ProductionReceipt__CompanyId_Id] ON [mfg].[ProductionReceipt] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_ProductionReceipt__ReceiptNo] ON [mfg].[ProductionReceipt] ([CompanyId], [ReceiptNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionReceipt__ProductionOrderId] ON [mfg].[ProductionReceipt] ([CompanyId], [ProductionOrderId]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionReceipt__WarehouseId] ON [mfg].[ProductionReceipt] ([CompanyId], [WarehouseId]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionReceipt__BatchId] ON [mfg].[ProductionReceipt] ([CompanyId], [BatchId]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionReceipt__JournalEntryId] ON [mfg].[ProductionReceipt] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_LabourLog__CompanyId_Id] ON [mfg].[LabourLog] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_mfg_LabourLog__EmployeeId_StartedAt] ON [mfg].[LabourLog] ([CompanyId], [EmployeeId], [StartedAt]);
CREATE NONCLUSTERED INDEX [IX_mfg_LabourLog__ProductionOrderId] ON [mfg].[LabourLog] ([CompanyId], [ProductionOrderId]);
CREATE NONCLUSTERED INDEX [IX_mfg_LabourLog__BomOperationId] ON [mfg].[LabourLog] ([CompanyId], [BomOperationId]);
CREATE NONCLUSTERED INDEX [IX_mfg_LabourLog__OperationId] ON [mfg].[LabourLog] ([CompanyId], [OperationId]);
CREATE NONCLUSTERED INDEX [IX_mfg_LabourLog__WorkCenterId] ON [mfg].[LabourLog] ([CompanyId], [WorkCenterId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_WastageRecord__CompanyId_Id] ON [mfg].[WastageRecord] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_WastageRecord__WastageNo] ON [mfg].[WastageRecord] ([CompanyId], [WastageNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_mfg_WastageRecord__ProductionOrderId] ON [mfg].[WastageRecord] ([CompanyId], [ProductionOrderId]);
CREATE NONCLUSTERED INDEX [IX_mfg_WastageRecord__FactoryId] ON [mfg].[WastageRecord] ([CompanyId], [FactoryId]);
CREATE NONCLUSTERED INDEX [IX_mfg_WastageRecord__WarehouseId] ON [mfg].[WastageRecord] ([CompanyId], [WarehouseId]);
CREATE NONCLUSTERED INDEX [IX_mfg_WastageRecord__VariantId] ON [mfg].[WastageRecord] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_mfg_WastageRecord__BatchId] ON [mfg].[WastageRecord] ([CompanyId], [BatchId]);
CREATE NONCLUSTERED INDEX [IX_mfg_WastageRecord__UnitId] ON [mfg].[WastageRecord] ([CompanyId], [UnitId]);
CREATE NONCLUSTERED INDEX [IX_mfg_WastageRecord__OperationId] ON [mfg].[WastageRecord] ([CompanyId], [OperationId]);
CREATE NONCLUSTERED INDEX [IX_mfg_WastageRecord__JournalEntryId] ON [mfg].[WastageRecord] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_mfg_ProductionCostLine__CompanyId_Id] ON [mfg].[ProductionCostLine] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_mfg_ProductionCostLine__ProductionOrderId] ON [mfg].[ProductionCostLine] ([CompanyId], [ProductionOrderId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_qc_Checkpoint__CompanyId_Id] ON [qc].[Checkpoint] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_qc_Checkpoint__Code] ON [qc].[Checkpoint] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_qc_Checkpoint__CategoryId] ON [qc].[Checkpoint] ([CompanyId], [CategoryId]);
CREATE NONCLUSTERED INDEX [IX_qc_Checkpoint__OperationId] ON [qc].[Checkpoint] ([CompanyId], [OperationId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_qc_Inspection__CompanyId_Id] ON [qc].[Inspection] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_qc_Inspection__InspectionNo] ON [qc].[Inspection] ([CompanyId], [InspectionNo]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_qc_Inspection__VariantId] ON [qc].[Inspection] ([CompanyId], [VariantId]);
CREATE NONCLUSTERED INDEX [IX_qc_Inspection__ProductionOrderId] ON [qc].[Inspection] ([CompanyId], [ProductionOrderId]);
CREATE NONCLUSTERED INDEX [IX_qc_Inspection__GoodsReceiptId] ON [qc].[Inspection] ([CompanyId], [GoodsReceiptId]);
CREATE NONCLUSTERED INDEX [IX_qc_Inspection__BatchId] ON [qc].[Inspection] ([CompanyId], [BatchId]);
CREATE NONCLUSTERED INDEX [IX_qc_Inspection__InspectorEmployeeId] ON [qc].[Inspection] ([CompanyId], [InspectorEmployeeId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_qc_InspectionResult__CompanyId_Id] ON [qc].[InspectionResult] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_qc_InspectionResult__InspectionId_CheckpointId] ON [qc].[InspectionResult] ([CompanyId], [InspectionId], [CheckpointId]);
CREATE NONCLUSTERED INDEX [IX_qc_InspectionResult__CheckpointId] ON [qc].[InspectionResult] ([CompanyId], [CheckpointId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_InstallmentPlan__CompanyId_Id] ON [ins].[InstallmentPlan] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_InstallmentPlan__Code] ON [ins].[InstallmentPlan] ([CompanyId], [Code]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_Loan__CompanyId_Id] ON [ins].[Loan] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_Loan__LoanNo] ON [ins].[Loan] ([CompanyId], [LoanNo]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_Loan__SalesInvoiceId] ON [ins].[Loan] ([CompanyId], [SalesInvoiceId]) WHERE [SalesInvoiceId] IS NOT NULL AND [IsDeleted] = 0 AND [Status] <> 'Cancelled';
CREATE NONCLUSTERED INDEX [IX_ins_Loan__CustomerId_Status] ON [ins].[Loan] ([CompanyId], [CustomerId], [Status]);
CREATE NONCLUSTERED INDEX [IX_ins_Loan__Status_MaturityDate] ON [ins].[Loan] ([CompanyId], [Status], [MaturityDate]);
CREATE NONCLUSTERED INDEX [IX_ins_Loan__BranchId] ON [ins].[Loan] ([CompanyId], [BranchId]);
CREATE NONCLUSTERED INDEX [IX_ins_Loan__PlanId] ON [ins].[Loan] ([CompanyId], [PlanId]);
CREATE NONCLUSTERED INDEX [IX_ins_Loan__BookingJournalEntryId] ON [ins].[Loan] ([CompanyId], [BookingJournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_LoanGuarantor__CompanyId_Id] ON [ins].[LoanGuarantor] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_LoanGuarantor__LoanId_Seq] ON [ins].[LoanGuarantor] ([CompanyId], [LoanId], [Seq]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_ins_LoanGuarantor__CustomerId] ON [ins].[LoanGuarantor] ([CompanyId], [CustomerId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_InstallmentSchedule__CompanyId_Id] ON [ins].[InstallmentSchedule] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_InstallmentSchedule__LoanId_ScheduleRevision_InstallmentNo] ON [ins].[InstallmentSchedule] ([CompanyId], [LoanId], [ScheduleRevision], [InstallmentNo]);
CREATE NONCLUSTERED INDEX [IX_ins_InstallmentSchedule__DueDate_Status] ON [ins].[InstallmentSchedule] ([CompanyId], [DueDate], [Status]);
CREATE NONCLUSTERED INDEX [IX_ins_InstallmentSchedule__LoanId_Status] ON [ins].[InstallmentSchedule] ([CompanyId], [LoanId], [Status]) INCLUDE ([DueDate]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_LoanCollection__CompanyId_Id] ON [ins].[LoanCollection] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_LoanCollection__CollectionNo] ON [ins].[LoanCollection] ([CompanyId], [CollectionNo]) WHERE [IsDeleted] = 0;
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_LoanCollection__ReceiptId] ON [ins].[LoanCollection] ([CompanyId], [ReceiptId]) WHERE [IsDeleted] = 0;
CREATE NONCLUSTERED INDEX [IX_ins_LoanCollection__LoanId_CollectionDate] ON [ins].[LoanCollection] ([CompanyId], [LoanId], [CollectionDate]);
CREATE NONCLUSTERED INDEX [IX_ins_LoanCollection__CollectedByEmployeeId] ON [ins].[LoanCollection] ([CompanyId], [CollectedByEmployeeId]);
CREATE NONCLUSTERED INDEX [IX_ins_LoanCollection__JournalEntryId] ON [ins].[LoanCollection] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_CollectionAllocation__CompanyId_Id] ON [ins].[CollectionAllocation] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_CollectionAllocation__CollectionId_ScheduleId] ON [ins].[CollectionAllocation] ([CompanyId], [CollectionId], [ScheduleId]);
CREATE NONCLUSTERED INDEX [IX_ins_CollectionAllocation__ScheduleId] ON [ins].[CollectionAllocation] ([CompanyId], [ScheduleId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_LateFeeCharge__CompanyId_Id] ON [ins].[LateFeeCharge] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_LateFeeCharge__ScheduleId_AssessmentDate] ON [ins].[LateFeeCharge] ([CompanyId], [ScheduleId], [AssessmentDate]);
CREATE NONCLUSTERED INDEX [IX_ins_LateFeeCharge__LoanId] ON [ins].[LateFeeCharge] ([CompanyId], [LoanId]);
CREATE NONCLUSTERED INDEX [IX_ins_LateFeeCharge__JournalEntryId] ON [ins].[LateFeeCharge] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_LoanAdvanceTransaction__CompanyId_Id] ON [ins].[LoanAdvanceTransaction] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_ins_LoanAdvanceTransaction__LoanId_TransactionDate] ON [ins].[LoanAdvanceTransaction] ([CompanyId], [LoanId], [TransactionDate]);
CREATE NONCLUSTERED INDEX [IX_ins_LoanAdvanceTransaction__CollectionId] ON [ins].[LoanAdvanceTransaction] ([CompanyId], [CollectionId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_EarlySettlement__CompanyId_Id] ON [ins].[EarlySettlement] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_ins_EarlySettlement__LoanId_Status] ON [ins].[EarlySettlement] ([CompanyId], [LoanId], [Status]);
CREATE NONCLUSTERED INDEX [IX_ins_EarlySettlement__CollectionId] ON [ins].[EarlySettlement] ([CompanyId], [CollectionId]);
CREATE NONCLUSTERED INDEX [IX_ins_EarlySettlement__JournalEntryId] ON [ins].[EarlySettlement] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_ins_LoanAdjustment__CompanyId_Id] ON [ins].[LoanAdjustment] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_ins_LoanAdjustment__LoanId_AdjustmentDate] ON [ins].[LoanAdjustment] ([CompanyId], [LoanId], [AdjustmentDate]);
CREATE NONCLUSTERED INDEX [IX_ins_LoanAdjustment__JournalEntryId] ON [ins].[LoanAdjustment] ([CompanyId], [JournalEntryId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sys_CompanySetting__CompanyId_Id] ON [sys].[CompanySetting] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sys_CompanySetting__BranchId_SettingKey] ON [sys].[CompanySetting] ([CompanyId], [BranchId], [SettingKey]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sys_NumberSequence__CompanyId_Id] ON [sys].[NumberSequence] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sys_NumberSequence__DocType_BranchId_PeriodKey] ON [sys].[NumberSequence] ([CompanyId], [DocType], [BranchId], [PeriodKey]);
CREATE NONCLUSTERED INDEX [IX_sys_NumberSequence__BranchId] ON [sys].[NumberSequence] ([CompanyId], [BranchId]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sys_Translation__CompanyId_Id] ON [sys].[Translation] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sys_Translation__ResourceKey_Locale] ON [sys].[Translation] ([CompanyId], [ResourceKey], [Locale]);
CREATE NONCLUSTERED INDEX [IX_sys_AuditLog__EntityName_EntityId] ON [sys].[AuditLog] ([EntityName], [EntityId]);
CREATE NONCLUSTERED INDEX [IX_sys_AuditLog__UserId_OccurredAt] ON [sys].[AuditLog] ([UserId], [OccurredAt]);
CREATE NONCLUSTERED INDEX [IX_sys_AuditLog__OccurredAt] ON [sys].[AuditLog] ([OccurredAt]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sys_IdempotencyKey__CompanyId_Id] ON [sys].[IdempotencyKey] ([CompanyId], [Id]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sys_IdempotencyKey__KeyValue_Endpoint] ON [sys].[IdempotencyKey] ([CompanyId], [KeyValue], [Endpoint]);
CREATE NONCLUSTERED INDEX [IX_sys_IdempotencyKey__ExpiresAt] ON [sys].[IdempotencyKey] ([CompanyId], [ExpiresAt]);
CREATE UNIQUE NONCLUSTERED INDEX [UX_sys_Attachment__CompanyId_Id] ON [sys].[Attachment] ([CompanyId], [Id]);
CREATE NONCLUSTERED INDEX [IX_sys_Attachment__EntityName_EntityId] ON [sys].[Attachment] ([CompanyId], [EntityName], [EntityId]);
CREATE NONCLUSTERED INDEX [IX_sys_BackupJob__StartedAt] ON [sys].[BackupJob] ([StartedAt]);
CREATE NONCLUSTERED INDEX [IX_sys_RestoreRequest__BackupJobId] ON [sys].[RestoreRequest] ([BackupJobId]);
GO

-- ============================================================ 5. IMMUTABILITY TRIGGERS
CREATE TRIGGER [inv].[trg_StockLedger_AppendOnly] ON [inv].[StockLedger] AFTER UPDATE, DELETE AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW 51000, 'inv.StockLedger is append-only. Post a reversal row instead of changing history.', 1;
END;
GO

CREATE TRIGGER [acc].[trg_JournalEntry_Protect] ON [acc].[JournalEntry] AFTER UPDATE, DELETE AS
BEGIN
    SET NOCOUNT ON;
    -- 1. Posted / reversed entries can never be deleted.
    IF EXISTS (SELECT 1 FROM deleted d WHERE d.[Status] <> 'Draft' AND NOT EXISTS (SELECT 1 FROM inserted i WHERE i.[Id] = d.[Id]))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51001, 'Posted journal entries cannot be deleted. Post a reversal entry instead.', 1;
    END;
    -- 2. Once posted, the financial identity of the entry is frozen (only Status Posted->Reversed and ReversedByEntryId may change).
    IF EXISTS (SELECT 1 FROM inserted i JOIN deleted d ON d.[Id] = i.[Id]
               WHERE d.[Status] <> 'Draft'
                 AND (i.[Status] = 'Draft' OR i.[CompanyId] <> d.[CompanyId] OR i.[EntryNo] <> d.[EntryNo]
                      OR i.[EntryDate] <> d.[EntryDate] OR i.[FiscalPeriodId] <> d.[FiscalPeriodId]
                      OR i.[TotalDebit] <> d.[TotalDebit] OR i.[TotalCredit] <> d.[TotalCredit]
                      OR ISNULL(i.[PostingKey], '') <> ISNULL(d.[PostingKey], '')))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51002, 'Posted journal entries are immutable. Post a reversal entry instead.', 1;
    END;
    -- 3. Draft -> Posted requires header totals to equal the sum of the lines.
    IF EXISTS (SELECT 1 FROM inserted i JOIN deleted d ON d.[Id] = i.[Id]
               WHERE d.[Status] = 'Draft' AND i.[Status] = 'Posted'
                 AND (i.[TotalDebit]  <> ISNULL((SELECT SUM(l.[Debit])  FROM [acc].[JournalLine] l WHERE l.[JournalEntryId] = i.[Id]), 0)
                   OR i.[TotalCredit] <> ISNULL((SELECT SUM(l.[Credit]) FROM [acc].[JournalLine] l WHERE l.[JournalEntryId] = i.[Id]), 0)))
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51003, 'Journal header totals do not match the journal lines.', 1;
    END;
END;
GO

CREATE TRIGGER [acc].[trg_JournalLine_Protect] ON [acc].[JournalLine] AFTER INSERT, UPDATE, DELETE AS
BEGIN
    SET NOCOUNT ON;
    -- Lines may only be added / changed / removed while the parent entry is still a Draft.
    IF EXISTS (SELECT 1 FROM (SELECT [JournalEntryId] FROM inserted UNION SELECT [JournalEntryId] FROM deleted) x
               JOIN [acc].[JournalEntry] e ON e.[Id] = x.[JournalEntryId] WHERE e.[Status] <> 'Draft')
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 51004, 'Lines of a posted journal entry are immutable. Post a reversal entry instead.', 1;
    END;
END;
GO

-- ============================================================ 6. ROW-LEVEL SECURITY (company isolation, defence in depth)
-- The API sets, once per connection and read-only:
--     EXEC sp_set_session_context @key = N'CompanyId',     @value = <company id>, @read_only = 1;
-- Migration / seeding tools use a dedicated, audited bypass:
--     EXEC sp_set_session_context @key = N'BypassRls',     @value = 1,            @read_only = 1;
-- No context set = no rows visible (fail closed).
CREATE FUNCTION [rls].[fn_CompanyPredicate](@CompanyId bigint)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN SELECT 1 AS [Allowed]
       WHERE  @CompanyId = TRY_CAST(SESSION_CONTEXT(N'CompanyId') AS bigint)
          OR  TRY_CAST(SESSION_CONTEXT(N'BypassRls') AS bit) = 1;
GO

CREATE SECURITY POLICY [rls].[CompanyIsolationPolicy]
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [core].[ExchangeRate],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [core].[ExchangeRate] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [core].[ExchangeRate] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [org].[CompanyBusinessProfile],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [org].[CompanyBusinessProfile] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [org].[CompanyBusinessProfile] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [org].[CompanyFeature],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [org].[CompanyFeature] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [org].[CompanyFeature] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [org].[Branch],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [org].[Branch] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [org].[Branch] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [org].[Factory],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [org].[Factory] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [org].[Factory] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [org].[Warehouse],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [org].[Warehouse] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [org].[Warehouse] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sec].[Role],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sec].[Role] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sec].[Role] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sec].[RolePermission],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sec].[RolePermission] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sec].[RolePermission] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sec].[UserRole],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sec].[UserRole] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sec].[UserRole] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sec].[UserBranchAccess],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sec].[UserBranchAccess] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sec].[UserBranchAccess] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[Unit],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[Unit] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[Unit] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[UnitConversion],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[UnitConversion] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[UnitConversion] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[Brand],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[Brand] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[Brand] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[Category],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[Category] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[Category] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[TaxRate],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[TaxRate] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[TaxRate] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[Product],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[Product] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[Product] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductAttribute],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductAttribute] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductAttribute] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductAttributeValue],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductAttributeValue] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductAttributeValue] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductVariant],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductVariant] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductVariant] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductVariantAttribute],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductVariantAttribute] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductVariantAttribute] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductUnit],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductUnit] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductUnit] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductBarcode],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductBarcode] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cat].[ProductBarcode] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[FiscalYear],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[FiscalYear] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[FiscalYear] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[FiscalPeriod],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[FiscalPeriod] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[FiscalPeriod] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[Account],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[Account] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[Account] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[CostCenter],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[CostCenter] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[CostCenter] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[AccountMapping],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[AccountMapping] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[AccountMapping] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[JournalEntry],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[JournalEntry] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[JournalEntry] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[JournalLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[JournalLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[JournalLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[PostingLog],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[PostingLog] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[PostingLog] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[AccountPeriodBalance],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[AccountPeriodBalance] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [acc].[AccountPeriodBalance] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cb].[CashBankAccount],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cb].[CashBankAccount] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cb].[CashBankAccount] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pay].[PaymentMethod],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pay].[PaymentMethod] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pay].[PaymentMethod] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cb].[FundTransfer],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cb].[FundTransfer] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cb].[FundTransfer] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cb].[BankReconciliation],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cb].[BankReconciliation] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cb].[BankReconciliation] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cb].[BankReconciliationItem],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cb].[BankReconciliationItem] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cb].[BankReconciliationItem] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [prc].[PriceList],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [prc].[PriceList] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [prc].[PriceList] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [prc].[PriceListItem],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [prc].[PriceListItem] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [prc].[PriceListItem] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [prc].[DiscountRule],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [prc].[DiscountRule] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [prc].[DiscountRule] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[CustomerGroup],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[CustomerGroup] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[CustomerGroup] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[SalesTerritory],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[SalesTerritory] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[SalesTerritory] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[Customer],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[Customer] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[Customer] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[CustomerAddress],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[CustomerAddress] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[CustomerAddress] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[CustomerKyc],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[CustomerKyc] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[CustomerKyc] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[DealerProfile],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[DealerProfile] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[DealerProfile] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[Supplier],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[Supplier] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[Supplier] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[SupplierProduct],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[SupplierProduct] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [par].[SupplierProduct] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[Department],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[Department] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[Department] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[Designation],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[Designation] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[Designation] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[Employee],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[Employee] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[Employee] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[SalaryComponent],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[SalaryComponent] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[SalaryComponent] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[EmployeeSalaryComponent],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[EmployeeSalaryComponent] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[EmployeeSalaryComponent] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[Attendance],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[Attendance] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[Attendance] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[LeaveType],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[LeaveType] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[LeaveType] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[LeaveApplication],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[LeaveApplication] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[LeaveApplication] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[EmployeeAdvance],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[EmployeeAdvance] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[EmployeeAdvance] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[PayrollRun],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[PayrollRun] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[PayrollRun] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[PayrollLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[PayrollLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[PayrollLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[PayrollLineComponent],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[PayrollLineComponent] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [hr].[PayrollLineComponent] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[Batch],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[Batch] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[Batch] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[SerialNumber],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[SerialNumber] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[SerialNumber] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockLedger],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockLedger] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockLedger] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockBalance],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockBalance] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockBalance] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockValuationLayer],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockValuationLayer] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockValuationLayer] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockReservation],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockReservation] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockReservation] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[ReorderRule],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[ReorderRule] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[ReorderRule] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockTransfer],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockTransfer] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockTransfer] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockTransferLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockTransferLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockTransferLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockAdjustment],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockAdjustment] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockAdjustment] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockAdjustmentLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockAdjustmentLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockAdjustmentLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[LineSerial],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[LineSerial] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[LineSerial] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockPeriodSnapshot],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockPeriodSnapshot] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [inv].[StockPeriodSnapshot] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [proj].[Project],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [proj].[Project] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [proj].[Project] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [proj].[ProjectMilestone],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [proj].[ProjectMilestone] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [proj].[ProjectMilestone] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cus].[CustomOrder],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cus].[CustomOrder] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cus].[CustomOrder] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cus].[CustomOrderItem],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cus].[CustomOrderItem] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cus].[CustomOrderItem] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cus].[CustomOrderStatusHistory],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cus].[CustomOrderStatusHistory] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [cus].[CustomOrderStatusHistory] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pos].[Counter],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pos].[Counter] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pos].[Counter] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pos].[CashRegisterSession],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pos].[CashRegisterSession] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pos].[CashRegisterSession] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pos].[CashMovement],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pos].[CashMovement] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pos].[CashMovement] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[Quotation],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[Quotation] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[Quotation] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[QuotationLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[QuotationLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[QuotationLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesOrder],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesOrder] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesOrder] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesOrderLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesOrderLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesOrderLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesInvoice],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesInvoice] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesInvoice] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesInvoiceLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesInvoiceLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesInvoiceLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesReturn],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesReturn] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesReturn] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesReturnLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesReturnLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[SalesReturnLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[Vehicle],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[Vehicle] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[Vehicle] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[DeliveryOrder],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[DeliveryOrder] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[DeliveryOrder] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[DeliveryOrderLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[DeliveryOrderLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[DeliveryOrderLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[CommissionRule],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[CommissionRule] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[CommissionRule] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[CommissionEntry],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[CommissionEntry] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sal].[CommissionEntry] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pay].[CustomerReceipt],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pay].[CustomerReceipt] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pay].[CustomerReceipt] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pay].[CustomerReceiptAllocation],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pay].[CustomerReceiptAllocation] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pay].[CustomerReceiptAllocation] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pay].[SupplierPayment],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pay].[SupplierPayment] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pay].[SupplierPayment] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseOrder],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseOrder] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseOrder] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseOrderLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseOrderLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseOrderLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[GoodsReceipt],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[GoodsReceipt] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[GoodsReceipt] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[GoodsReceiptLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[GoodsReceiptLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[GoodsReceiptLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseInvoice],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseInvoice] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseInvoice] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseInvoiceLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseInvoiceLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseInvoiceLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseReturn],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseReturn] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseReturn] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseReturnLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseReturnLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pur].[PurchaseReturnLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pay].[SupplierPaymentAllocation],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pay].[SupplierPaymentAllocation] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [pay].[SupplierPaymentAllocation] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [exp].[ExpenseCategory],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [exp].[ExpenseCategory] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [exp].[ExpenseCategory] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [exp].[Expense],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [exp].[Expense] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [exp].[Expense] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [exp].[IncomeCategory],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [exp].[IncomeCategory] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [exp].[IncomeCategory] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [exp].[IncomeEntry],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [exp].[IncomeEntry] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [exp].[IncomeEntry] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[WorkCenter],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[WorkCenter] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[WorkCenter] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[Operation],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[Operation] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[Operation] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[Bom],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[Bom] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[Bom] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[BomLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[BomLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[BomLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[BomOperation],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[BomOperation] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[BomOperation] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionPlan],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionPlan] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionPlan] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionPlanLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionPlanLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionPlanLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionOrder],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionOrder] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionOrder] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionOrderMaterial],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionOrderMaterial] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionOrderMaterial] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[MaterialIssue],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[MaterialIssue] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[MaterialIssue] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[MaterialIssueLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[MaterialIssueLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[MaterialIssueLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionReceipt],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionReceipt] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionReceipt] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[LabourLog],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[LabourLog] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[LabourLog] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[WastageRecord],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[WastageRecord] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[WastageRecord] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionCostLine],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionCostLine] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [mfg].[ProductionCostLine] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [qc].[Checkpoint],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [qc].[Checkpoint] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [qc].[Checkpoint] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [qc].[Inspection],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [qc].[Inspection] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [qc].[Inspection] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [qc].[InspectionResult],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [qc].[InspectionResult] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [qc].[InspectionResult] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[InstallmentPlan],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[InstallmentPlan] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[InstallmentPlan] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[Loan],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[Loan] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[Loan] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[LoanGuarantor],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[LoanGuarantor] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[LoanGuarantor] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[InstallmentSchedule],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[InstallmentSchedule] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[InstallmentSchedule] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[LoanCollection],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[LoanCollection] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[LoanCollection] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[CollectionAllocation],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[CollectionAllocation] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[CollectionAllocation] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[LateFeeCharge],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[LateFeeCharge] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[LateFeeCharge] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[LoanAdvanceTransaction],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[LoanAdvanceTransaction] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[LoanAdvanceTransaction] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[EarlySettlement],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[EarlySettlement] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[EarlySettlement] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[LoanAdjustment],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[LoanAdjustment] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [ins].[LoanAdjustment] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[CompanySetting],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[CompanySetting] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[CompanySetting] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[NumberSequence],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[NumberSequence] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[NumberSequence] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[Translation],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[Translation] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[Translation] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[AuditLog],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[AuditLog] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[AuditLog] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[IdempotencyKey],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[IdempotencyKey] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[IdempotencyKey] AFTER UPDATE,
    ADD FILTER PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[Attachment],
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[Attachment] AFTER INSERT,
    ADD BLOCK PREDICATE [rls].[fn_CompanyPredicate]([CompanyId]) ON [sys].[Attachment] AFTER UPDATE
WITH (STATE = ON, SCHEMABINDING = ON);
GO

-- ============================================================ 7. END OF DRAFT
-- Remove the SET NOEXEC guard at the top only when Phase 2 execution is explicitly approved.
SET NOEXEC OFF;
GO
