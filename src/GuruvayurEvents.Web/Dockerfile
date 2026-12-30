# syntax=docker/dockerfile:1
FROM mcr.microsoft.com/dotnet/sdk:10.0-noble AS build
WORKDIR /source

COPY Directory.Build.props Directory.Packages.props ./
COPY src/GuruvayurEvents.Web/GuruvayurEvents.Web.csproj src/GuruvayurEvents.Web/
RUN dotnet restore src/GuruvayurEvents.Web/GuruvayurEvents.Web.csproj

COPY src/GuruvayurEvents.Web/ src/GuruvayurEvents.Web/
RUN dotnet publish src/GuruvayurEvents.Web/GuruvayurEvents.Web.csproj \
    --configuration Release \
    --no-restore \
    --output /app

FROM mcr.microsoft.com/dotnet/aspnet:10.0-noble AS runtime
WORKDIR /app
COPY --from=build /app .
USER $APP_UID
EXPOSE 8080
ENTRYPOINT ["dotnet", "GuruvayurEvents.Web.dll"]

