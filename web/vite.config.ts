import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig({
    plugins: [react()],
    server: {
        port: 1950,
        proxy: {
            '/api': {
                target: 'http://127.0.0.1:1947',
                changeOrigin: true,
            },
        },
    },
    build: {
        // Keep large syntax-highlighting/icon dependencies out of the main bundle.
        rolldownOptions: {
            output: {
                codeSplitting: {
                    groups: [
                        { name: 'highlight', test: /highlight\.js/ },
                        { name: 'icons', test: /@phosphor-icons/ },
                        { name: 'react', test: /node_modules[\\/]react(?:-dom)?[\\/]/ },
                    ],
                },
            },
        },
    },
});
