const server = {
  host: "127.0.0.1",
  port: 5173,
  strictPort: true,
  proxy: {
    "/api/": {
      target: process.env.API_URL || "http://127.0.0.1:8000",
      rewrite: (p) => p.slice(4),
    },
  },
};
export default { server, preview: server };

