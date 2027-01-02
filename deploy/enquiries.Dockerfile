FROM mcr.microsoft.com/dotnet/aspnet:10.0-noble
WORKDIR /app
COPY publish/ ./
RUN chmod -R a+rX /app/wwwroot
USER $APP_UID
ENTRYPOINT ["dotnet","GuruvayurEvents.Web.dll"]
