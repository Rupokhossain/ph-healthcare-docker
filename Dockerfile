# FROM node:24-slim

# WORKDIR /app

# # Prisma 7 ও Linux-এর জন্য OpenSSL
# RUN apt-get update -y && apt-get install -y openssl

# # আগে package ফাইল কপি ও ইনস্টল (ক্যাশিংয়ের জন্য)
# COPY package*.json ./
# RUN npm install

# # Prisma 7 স্কিমা ও কনফিগ কপি করে ক্লায়েন্ট জেনারেট
# # Prisma 7 স্কিমা ও কনফিগ কপি করে ক্লায়েন্ট জেনারেট
# COPY prisma ./prisma/
# COPY prisma.config.ts ./
# RUN DATABASE_URL="postgresql://dummy:dummy@localhost:5432/dummy" npx prisma generate

# # বাকি সব কোড ও .ejs টেমপ্লেট কপি
# COPY . .


# # আগে মাইগ্রেশন (যাতে seedSuperAdmin এরর না দেয়), তারপর সার্ভার স্টার্ট
# CMD ["sh", "-c", "npx prisma migrate deploy && npx tsx src/server.ts"]



# ---------------------------------------------------

# ==========================================
# STAGE 1: BUILDER (অস্থায়ী তৈরির ঘর)
# ==========================================
FROM node:24-slim AS builder

WORKDIR /app

COPY package*.json ./
RUN npm ci

COPY prisma ./prisma/
COPY prisma.config.ts ./

# Prisma Client জেনারেট (src/generated তৈরি হবে)
RUN DATABASE_URL="postgresql://dummy:dummy@localhost:5432/dummy" npx prisma generate


# ==========================================
# STAGE 2: RUNNER (আসল প্রোডাকশন ঘর - হালকা)
# ==========================================
FROM node:24-slim AS runner

WORKDIR /app

# OpenSSL ইনস্টল করেই সাথে সাথে apt ক্যাশ ডিলিট (সাইজ কমানোর জন্য)
RUN apt-get update -y && apt-get install -y openssl && rm -rf /var/lib/apt/lists/*

# শুধু আসল dependencies নেওয়া (biome, typescript, @types/* বাদ!) + npm ক্যাশ ডিলিট
COPY package*.json ./
RUN npm ci --omit=dev && npm install --no-save tsx@4 prisma@7 && npm cache clean --force

# সোর্স কোড ও Stage 1 (builder) থেকে জেনারেট হওয়া Prisma ফাইল কপি
COPY src ./src
COPY --from=builder /app/src/generated ./src/generated
COPY prisma ./prisma
COPY prisma.config.ts tsconfig.json ./

EXPOSE 5000

CMD ["sh", "-c", "npx prisma migrate deploy && npx tsx src/server.ts"]