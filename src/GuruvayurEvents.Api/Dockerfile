# syntax=docker/dockerfile:1
FROM mcr.microsoft.com/dotnet/sdk:10.0-noble AS build
WORKDIR /source

COPY Directory.Build.props Directory.Packages.props GuruvayurEvents.slnx ./
COPY src/GuruvayurEvents.Api/GuruvayurEvents.Api.csproj src/GuruvayurEvents.Api/
COPY src/GuruvayurEvents.Application/GuruvayurEvents.Application.csproj src/GuruvayurEvents.Application/
COPY src/GuruvayurEvents.Domain/GuruvayurEvents.Domain.csproj src/GuruvayurEvents.Domain/
COPY src/GuruvayurEvents.Infrastructure/GuruvayurEvents.Infrastructure.csproj src/GuruvayurEvents.Infrastructure/
RUN dotnet restore src/GuruvayurEvents.Api/GuruvayurEvents.Api.csproj

COPY src/ src/
RUN dotnet publish src/GuruvayurEvents.Api/GuruvayurEvents.Api.csproj \
    --configuration Release \
    --no-restore \
    --output /app

FROM mcr.microsoft.com/dotnet/aspnet:10.0-noble AS runtime
WORKDIR /app
COPY --from=build /app .
USER $APP_UID
EXPOSE 8080
ENTRYPOINT ["dotnet", "GuruvayurEvents.Api.dll"]

